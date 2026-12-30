import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 商业化与去广告服务（Google Ads + In-App Purchase 终身买断）
/// 100% 采用 Google Play 官方 Billing 与 License Testing，无任何可被反编译的前端暗号后门。
class MonetizationService extends ChangeNotifier {
  static final MonetizationService _instance = MonetizationService._internal();
  factory MonetizationService() => _instance;
  MonetizationService._internal();

  // ==================== 配置常量 ====================
  /// Phase 1 广告总开关：AdMob 验证通过并填入正式 App ID / 广告单元 ID 后，改为 true 即可恢复广告。
  static const bool kAdsEnabled = false;

  /// Google Play 内购商品 ID (需在 Google Play Console 建立「非消耗型商品」)
  static const String kLifetimeProductId = 'ac_remote_lifetime_pro';

  // AdMob 广告单元 ID（默认使用 Google 官方测试 ID，正式发布时请替换为你自己的 AdMob 广告位 ID）
  static String get bannerAdUnitId {
    if (kDebugMode) {
      // 官方 Android 测试 Banner ID
      return 'ca-app-pub-3940256099942544/6300978111';
    }
    // TODO: 生产环境请在此处填入你在 AdMob 控制台创建的正式横幅广告 ID
    return 'ca-app-pub-3940256099942544/6300978111';
  }

  static String get interstitialAdUnitId {
    if (kDebugMode) {
      // 官方 Android 测试插页广告 ID
      return 'ca-app-pub-3940256099942544/1033173712';
    }
    // TODO: 生产环境请在此处填入你在 AdMob 控制台创建的正式插页广告 ID
    return 'ca-app-pub-3940256099942544/1033173712';
  }

  // ==================== 状态变量 ====================
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isPro = false;
  bool _isAvailable = false;
  ProductDetails? _lifetimeProduct;
  bool _isLoadingProduct = false;
  Completer<bool>? _restoreCompleter;

  // 广告相关
  BannerAd? _bannerAd;
  bool _isBannerLoaded = false;
  InterstitialAd? _interstitialAd;
  bool _isInterstitialLoading = false;
  DateTime? _lastInterstitialShowTime;
  int _actionClickCount = 0;

  // Getters
  bool get isPro => _isPro;
  bool get isAvailable => _isAvailable;
  ProductDetails? get lifetimeProduct => _lifetimeProduct;
  bool get isLoadingProduct => _isLoadingProduct;
  BannerAd? get bannerAd => _bannerAd;
  bool get isBannerLoaded => _isBannerLoaded;

  // ==================== 初始化 ====================
  Future<void> init() async {
    // 1. 读取本地缓存的 Pro 状态（离线也能秒开无广告）
    final prefs = await SharedPreferences.getInstance();
    _isPro = prefs.getBool('is_pro_user') ?? false;

    // 2. 初始化 Google Mobile Ads（受 kAdsEnabled 总开关控制）
    if (kAdsEnabled) {
      try {
        await MobileAds.instance.initialize();
      } catch (e) {
        debugPrint('[Monetization] MobileAds init error: $e');
      }
    }

    // 3. 初始化 In-App Purchase 监听（隔离异常，避免 Play 服务故障阻塞启动）
    try {
      _isAvailable = await _iap.isAvailable();
      if (_isAvailable) {
        final purchaseUpdated = _iap.purchaseStream;
        _subscription = purchaseUpdated.listen(
          _onPurchaseUpdate,
          onDone: () => _subscription?.cancel(),
          onError: (error) => debugPrint('[Monetization] Purchase stream error: $error'),
        );
        // 启动时自动从 Google Play 检索商品详情并静默恢复已购买权益
        await _loadProducts();
        await _restorePurchasesSilently();
      }
    } catch (e) {
      debugPrint('[Monetization] IAP init error: $e');
      _isAvailable = false;
    }

    // 4. 如果启用广告且非 Pro 用户，预先加载广告
    if (kAdsEnabled && !_isPro) {
      loadBannerAd();
      loadInterstitialAd();
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _bannerAd?.dispose();
    _interstitialAd?.dispose();
    super.dispose();
  }

  // ==================== 广告管理 ====================
  void loadBannerAd() {
    if (!kAdsEnabled || _isPro) return;
    _bannerAd?.dispose();
    _isBannerLoaded = false;

    _bannerAd = BannerAd(
      adUnitId: bannerAdUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          _isBannerLoaded = true;
          notifyListeners();
        },
        onAdFailedToLoad: (ad, err) {
          debugPrint('[Monetization] Banner failed to load: $err');
          ad.dispose();
          _bannerAd = null;
          _isBannerLoaded = false;
          notifyListeners();
        },
      ),
    )..load();
  }

  void loadInterstitialAd() {
    if (!kAdsEnabled || _isPro || _isInterstitialLoading) return;
    _isInterstitialLoading = true;

    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoading = false;
          _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd = null;
              loadInterstitialAd(); // 关闭后预载下一个
            },
            onAdFailedToShowFullScreenContent: (ad, err) {
              ad.dispose();
              _interstitialAd = null;
              loadInterstitialAd();
            },
          );
        },
        onAdFailedToLoad: (err) {
          debugPrint('[Monetization] Interstitial failed to load: $err');
          _interstitialAd = null;
          _isInterstitialLoading = false;
        },
      ),
    );
  }

  /// 适度展示插页广告（带冷却保护与动作计数，Pro 用户绝不展示）
  void showInterstitialAdIfAppropriate({bool force = false}) {
    if (!kAdsEnabled || _isPro) return;

    _actionClickCount++;
    final now = DateTime.now();

    // 冷却逻辑：至少隔 90 秒，或者强制触发且距离上次至少 30 秒
    if (_lastInterstitialShowTime != null) {
      final diff = now.difference(_lastInterstitialShowTime!).inSeconds;
      if (force && diff < 30) return;
      if (!force && diff < 90) return;
    }

    // 动作频次逻辑：如果非强制，每点击 10 次动作才尝试弹一次
    if (!force && _actionClickCount % 10 != 0) return;

    if (_interstitialAd != null) {
      _lastInterstitialShowTime = now;
      _interstitialAd!.show();
    } else {
      loadInterstitialAd();
    }
  }

  // ==================== Google Play 官方内购 IAP ====================
  Future<void> _loadProducts() async {
    _isLoadingProduct = true;
    notifyListeners();

    try {
      final response = await _iap.queryProductDetails({kLifetimeProductId});
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint('[Monetization] Products not found on Google Play: ${response.notFoundIDs}');
      }
      if (response.productDetails.isNotEmpty) {
        _lifetimeProduct = response.productDetails.firstWhere(
          (p) => p.id == kLifetimeProductId,
          orElse: () => response.productDetails.first,
        );
      }
    } catch (e) {
      debugPrint('[Monetization] Query products failed: $e');
    } finally {
      _isLoadingProduct = false;
      notifyListeners();
    }
  }

  /// 购买终身买断配套（调用 Google Play 官方结账底座）
  /// 返回 null 表示成功发起购买请求，返回字符串表示具体的失败原因
  Future<String?> buyLifetimeProduct() async {
    if (!_isAvailable) {
      return 'Google Play 商店服务未就绪，请确保手机已安装 Google Play 商店并已登录 Google 账号。';
    }

    if (_lifetimeProduct == null) {
      await _loadProducts();
      if (_lifetimeProduct == null) {
        return 'Google Play 尚未同步商品 "$kLifetimeProductId"。请确认已在 Google Play 控制台的「应用内商品」中创建并激活此商品（新创建商品通常需等待 15-30 分钟同步）。';
      }
    }

    try {
      final purchaseParam = PurchaseParam(productDetails: _lifetimeProduct!);
      final success = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
      if (!success) {
        return '发起 Google Play 购买请求失败，请稍后再试。';
      }
      return null;
    } catch (e) {
      return '调起 Google 支付面板失败: $e';
    }
  }

  /// 恢复购买（换机/重装时，向 Google 服务器同步已购买权益）
  /// 等待 purchaseStream 异步回传结果（带超时兜底），避免调用方立即读取到过期的 isPro。
  Future<bool> restorePurchases({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (!_isAvailable) return _isPro;

    if (_isPro) {
      await _iap.restorePurchases();
      return true;
    }

    final completer = Completer<bool>();
    _restoreCompleter = completer;
    try {
      await _iap.restorePurchases();
      return await completer.future.timeout(
        timeout,
        onTimeout: () => _isPro,
      );
    } catch (e) {
      debugPrint('[Monetization] Restore purchases error: $e');
      return _isPro;
    } finally {
      if (identical(_restoreCompleter, completer)) {
        _restoreCompleter = null;
      }
    }
  }

  Future<void> _restorePurchasesSilently() async {
    try {
      if (_isAvailable) {
        await _iap.restorePurchases();
      }
    } catch (e) {
      debugPrint('[Monetization] Silent restore error: $e');
    }
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) async {
    for (final purchase in purchaseDetailsList) {
      if (purchase.status == PurchaseStatus.pending) {
        // 正在处理付款中
        continue;
      }

      if (purchase.status == PurchaseStatus.error) {
        debugPrint('[Monetization] Purchase error: ${purchase.error}');
        final completer = _restoreCompleter;
        if (completer != null && !completer.isCompleted) {
          completer.complete(_isPro);
        }
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        if (purchase.productID == kLifetimeProductId) {
          await _setProStatus(true);
          final completer = _restoreCompleter;
          if (completer != null && !completer.isCompleted) {
            completer.complete(true);
          }
        }
      }

      if (purchase.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(purchase);
        } catch (e) {
          debugPrint('[Monetization] completePurchase error: $e');
        }
      }
    }
  }

  Future<void> _setProStatus(bool pro) async {
    _isPro = pro;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_pro_user', pro);

    if (pro) {
      // 销毁广告释放资源
      _bannerAd?.dispose();
      _bannerAd = null;
      _isBannerLoaded = false;
      _interstitialAd?.dispose();
      _interstitialAd = null;
    }

    notifyListeners();
  }

  /// 开发者本地快速测试通道（用于在 Google Play 审核等待期快速验证 Pro 效果）
  Future<void> setDevTestProStatus(bool pro) async {
    await _setProStatus(pro);
    if (kAdsEnabled && !pro) {
      loadBannerAd();
      loadInterstitialAd();
    }
  }
}
