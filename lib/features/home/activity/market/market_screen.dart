part of '../../home_page.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  int _tab = 1;

  // Будущее создаётся один раз: прежний вариант внутри FutureBuilder
  // пересоздавал его при каждой перерисовке и дёргал сеть заново.
  late final Future<List<Coin>> _coinsFuture = CoinService.fetchTopCoins();

  Future<void> _openHistoryPage() async {
    await Navigator.of(context).pushNamed('/history');
  }

  Future<void> _openAiAgentChatPage() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AiAgentChatPage()));
  }

  void _handleTabChange(int value) {
    if (value == 0) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
      return;
    }
    if (value == 2) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const RewardsPage()));
      return;
    }
    setState(() => _tab = value);
    if (value == 3) {
      _openHistoryPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final wallet = WalletScope.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final scaffoldBg = theme.scaffoldBackgroundColor;

    return Scaffold(
      extendBody: true,
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          AnimatedNeonBackground(isDark: isDark),
          if (isDark) ...[
            // RepaintBoundary: каждое свечение — отдельный слой,
            // прокрутка списка не перерисовывает их растеризацию
            const Positioned(
              top: -40,
              right: -10,
              child: RepaintBoundary(
                child: _GlowCircle(
                  diameter: 240,
                  color: Color.fromARGB(255, 125, 71, 250),
                  opacity: 0.8,
                ),
              ),
            ),
            const Positioned(
              top: 250,
              left: -70,
              child: RepaintBoundary(
                child: _GlowCircle(
                  diameter: 200,
                  color: Color(0xFF60A5FA),
                  opacity: 0.7,
                ),
              ),
            ),
            const Positioned(
              bottom: -20,
              left: -40,
              child: RepaintBoundary(
                child: _GlowCircle(
                  diameter: 210,
                  color: Color(0xFF7C3AED),
                  opacity: 0.8,
                ),
              ),
            ),
            const Positioned(
              bottom: -20,
              right: -40,
              child: RepaintBoundary(
                child: _GlowCircle(
                  diameter: 220,
                  color: Color(0xFF34D399),
                  opacity: 0.8,
                ),
              ),
            ),
          ],
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: HomeTopBar(
                      username: auth.currentUser?.username ?? 'Wallet',
                      isDark: isDark,
                      onWallets: () => showWalletsSheet<void>(context),
                      onSettings: () async {
                        await Navigator.pushNamed(context, '/settings');
                      },
                      onLogout: () async {
                        wallet.clearDevProfile();
                        await auth.logout();
                        if (!context.mounted) return;
                        Navigator.pushReplacementNamed(context, '/login');
                      },
                    ),
                  ),
                ),
                Positioned.fill(
                  top: 69,
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 190),
                    children: [
                      Text(
                        'Список котировок',
                        style: TextStyle(fontFamily: 'Inter', 
                          color: primaryTextColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FutureBuilder<List<Coin>>(
                        future: _coinsFuture,
                        builder: (context, snap) {
                          if (snap.connectionState == ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          if (snap.hasError) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'Ошибка загрузки курсов. Проверьте интернет и попробуйте позже.',
                                  style: TextStyle(fontFamily: 'Inter', 
                                    color: primaryTextColor,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          }
                          final coins = snap.data ?? <Coin>[];
                          // builder вместо eager-цикла: строятся только
                          // видимые строки списка
                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: coins.length,
                            itemBuilder: (context, i) =>
                                _MarketRow(coin: coins[i]),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNav(
        index: _tab,
        onChanged: _handleTabChange,
        onQrTap: _openAiAgentChatPage,
        isDark: isDark,
      ),
    );
  }
}

class _MarketRow extends StatelessWidget {
  const _MarketRow({required this.coin});

  final Coin coin;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final avatarBg = isDark ? const Color(0xFF151B2D) : Colors.white;
    final isNegative = coin.change24h < 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CoinDetailPage(
                symbol: coin.symbol,
                name: coin.name,
                coinId: coin.id,
                priceUsd: coin.priceUsd,
                change24h: coin.change24h,
              ),
            ),
          );
        },
        child: GlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: avatarBg,
              child: Text(
                coin.symbol.substring(0, 1),
                style: TextStyle(fontFamily: 'Inter', 
                  color: primaryTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    coin.symbol,
                    style: TextStyle(fontFamily: 'Inter', 
                      color: primaryTextColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
            SizedBox(
              width: 110,
              height: 38,
              child: (coin.sparkline != null && coin.sparkline!.length >= 2)
                  ? _Sparkline(
                      data: coin.sparkline!,
                      color: isNegative
                          ? const Color(0xFFFF6B6B)
                          : const Color(0xFF31E6D2),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  coin.formattedPrice,
                  style: TextStyle(fontFamily: 'Inter', 
                    color: primaryTextColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  coin.formattedChange,
                  style: TextStyle(fontFamily: 'Inter', 
                    color: isNegative
                        ? const Color(0xFFFF6B6B)
                        : const Color(0xFF40C977),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.data, required this.color});

  final List<double> data;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparklinePainter(data: data, color: color),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.data, required this.color});

  final List<double> data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2 || size.width == 0 || size.height == 0) return;
    final minValue = data.reduce((a, b) => a < b ? a : b);
    final maxValue = data.reduce((a, b) => a > b ? a : b);
    final range = (maxValue - minValue).abs();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final x = i / (data.length - 1) * size.width;
      final normalized = range == 0 ? 0.5 : (data[i] - minValue) / range;
      final y = size.height - (normalized * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.color != color;
  }
}
