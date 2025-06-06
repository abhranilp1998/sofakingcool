import 'package:flutter/material.dart';
import 'dart:ui';
import 'dart:math' as math;

void main() {
  runApp(const SickWebPage());
}

class SickWebPage extends StatelessWidget {
  const SickWebPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sick Web Page',
      theme: ThemeData(fontFamily: 'Roboto'),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _fadeIn;
  late Animation<double> _pulse;
  late Animation<double> _rotation;
  bool _hovering = false;
  Offset _mousePosition = const Offset(400, 300);
  bool _showEffects = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _rotationController = AnimationController(
      duration: const Duration(seconds: 20),
      vsync: this,
    );

    _fadeIn = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    _pulse = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _rotation = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _rotationController, curve: Curves.linear),
    );

    _controller.forward();
    _pulseController.repeat(reverse: true);
    _rotationController.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulseController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFF0a0a0a),
      body: Stack(
        children: [
          // 🌌 Enhanced Multi-layer Background
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.8,
                colors: [
                  Color(0xFF1a1a2e),
                  Color(0xFF16213e),
                  Color(0xFF0f3460),
                  Color(0xFF0a0a0a),
                ],
                stops: [0.0, 0.3, 0.7, 1.0],
              ),
            ),
          ),

          // ✨ Animated Floating Particles
          ...List.generate(
            12,
            (index) => AnimatedBuilder(
              animation: _rotationController,
              builder: (context, child) {
                final angle = _rotation.value + (index * 0.5);
                final radius = 200 + (index * 30);
                final x = screenWidth / 2 + math.cos(angle) * radius;
                final y = screenHeight / 2 + math.sin(angle) * radius;

                return Positioned(
                  left: x,
                  top: y,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulse.value * (0.3 + index * 0.05),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: [
                              Colors.white,
                              Colors.blueAccent,
                              Colors.purpleAccent,
                              Colors.cyanAccent,
                            ][index % 4].withOpacity(0.4),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: [
                                  Colors.white,
                                  Colors.blueAccent,
                                  Colors.purpleAccent,
                                  Colors.cyanAccent,
                                ][index % 4].withOpacity(0.6),
                                blurRadius: 15,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),

          // 💎 Enhanced Glass Card with 3D Transform
          Center(
            child: MouseRegion(
              onEnter: (_) => setState(() {
                _showEffects = true;
                _hovering = true;
              }),
              onExit: (_) => setState(() {
                _showEffects = false;
                _hovering = false;
                _mousePosition = Offset(screenWidth * 0.4, screenHeight * 0.4);
              }),
              onHover: (event) {
                setState(() {
                  _mousePosition = event.localPosition;
                });
              },
              child: FadeTransition(
                opacity: _fadeIn,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  transform: _get3DTransform(screenWidth, screenHeight),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(35),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: _hovering ? 12 : 20,
                        sigmaY: _hovering ? 12 : 20,
                      ),
                      child: Stack(
                        children: [
                          // 🎨 Dynamic Animated Background
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 500),
                            width: screenWidth * 0.85,
                            height: screenHeight * 0.85,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white.withOpacity(
                                    _hovering ? 0.2 : 0.1,
                                  ),
                                  Colors.blue.withOpacity(
                                    _hovering ? 0.15 : 0.08,
                                  ),
                                  Colors.purple.withOpacity(
                                    _hovering ? 0.15 : 0.08,
                                  ),
                                  Colors.cyan.withOpacity(
                                    _hovering ? 0.1 : 0.05,
                                  ),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(35),
                              border: Border.all(
                                color: _hovering
                                    ? Colors.white.withOpacity(0.5)
                                    : Colors.white.withOpacity(0.25),
                                width: _hovering ? 2.5 : 1.8,
                              ),
                            ),
                          ),

                          // 🌟 Enhanced Interactive Glow Effect
                          if (_showEffects)
                            Positioned(
                              left: _mousePosition.dx - 150,
                              top: _mousePosition.dy - 150,
                              child: IgnorePointer(
                                child: Container(
                                  width: 300,
                                  height: 300,
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      colors: [
                                        Colors.white.withOpacity(0.15),
                                        Colors.blueAccent.withOpacity(0.1),
                                        Colors.purpleAccent.withOpacity(0.08),
                                        Colors.transparent,
                                      ],
                                      stops: const [0.0, 0.3, 0.6, 1.0],
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),

                          // 📝 Enhanced Main Content
                          Container(
                            width: screenWidth * 0.85,
                            height: screenHeight * 0.85,
                            padding: const EdgeInsets.all(50),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // ✨ Animated Title with Multiple Effects
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 400),
                                  style: TextStyle(
                                    fontSize: _hovering ? 48 : 42,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        blurRadius: _hovering ? 25 : 15,
                                        color: _hovering
                                            ? Colors.cyanAccent
                                            : Colors.blueAccent,
                                        offset: const Offset(0, 0),
                                      ),
                                      if (_hovering) ...[
                                        const Shadow(
                                          blurRadius: 50,
                                          color: Colors.purpleAccent,
                                          offset: Offset(0, 0),
                                        ),
                                        const Shadow(
                                          blurRadius: 80,
                                          color: Colors.blueAccent,
                                          offset: Offset(2, 2),
                                        ),
                                      ],
                                    ],
                                  ),
                                  child: const Text("Abhranil Paul"),
                                ),

                                const SizedBox(height: 35),

                                // 📱 Enhanced Description with Typewriter Effect
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 400),
                                  style: TextStyle(
                                    fontSize: _hovering ? 20 : 18,
                                    color: _hovering
                                        ? Colors.white.withOpacity(0.95)
                                        : Colors.white70,
                                    height: 1.7,
                                    letterSpacing: 0.5,
                                  ),
                                  child: const Text("""
lorem ipsum
donor 

""", textAlign: TextAlign.center),
                                ),

                                const SizedBox(height: 60),

                                // 🎯 Enhanced Interactive Button Row
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: EnhancedHoverButton(
                                        label: '🚀 Get Started',
                                        onPressed: () => _showDialog(
                                          """
Add Functionality.\n
Do something!"""
                                          "\nFlutter is \n"
                                          """
Shit."""
                                          ""
                                          "",
                                        ),
                                        isPrimary: true,
                                        icon: Icons.rocket_launch,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: EnhancedHoverButton(
                                        label: '💻 GitHub',
                                        onPressed: () => _showDialog(
                                          'Check out my repositories!',
                                        ),
                                        icon: Icons.code,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: EnhancedHoverButton(
                                        label: '🔗 LinkedIn',
                                        onPressed: () => _showDialog(
                                          'Let\'s \nconnect professionally!\n\nHowever I do not have a LinkedIN Account. :(',
                                        ),
                                        icon: Icons.person,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: EnhancedHoverButton(
                                        label: '✉️ Contact',
                                        onPressed: () => _showDialog(
                                          'Drop me a message!\nI plan to add email here or something\nIDK Sometime',
                                        ),
                                        icon: Icons.mail,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // ✨ Enhanced Mouse Follower with Trail Effect
                          if (_showEffects)
                            Positioned(
                              left: _mousePosition.dx - 20,
                              top: _mousePosition.dy - 20,
                              child: IgnorePointer(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 100),
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        Colors.white.withOpacity(0.3),
                                        Colors.blueAccent.withOpacity(0.2),
                                        Colors.transparent,
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.8),
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.cyanAccent.withOpacity(
                                          0.6,
                                        ),
                                        blurRadius: 25,
                                        spreadRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Matrix4 _get3DTransform(double screenWidth, double screenHeight) {
    if (!_hovering) return Matrix4.identity();

    final cardWidth = screenWidth * 0.85;
    final cardHeight = screenHeight * 0.85;

    final relativeX = (_mousePosition.dx / cardWidth) * 2 - 1;
    final relativeY = (_mousePosition.dy / cardHeight) * 2 - 1;

    return Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateX(-relativeY * 0.08)
      ..rotateY(relativeX * 0.08)
      ..scale(1.03);
  }

  void _showDialog(String message) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (context) => AlertDialog(
        elevation: 24,
        backgroundColor: const Color(0xFF1a1a2e),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(25),
          side: BorderSide(color: Colors.white.withOpacity(0.2), width: 1.5),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        title: Row(
          children: [
            Icon(
              Icons.emoji_objects_outlined,
              color: Colors.amberAccent,
              size: 30,
            ),
            SizedBox(width: 12),
            Text(
              'Hello! 👋',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22,
                shadows: [
                  Shadow(color: Colors.black.withOpacity(0.5), blurRadius: 5),
                ],
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(
            color: Colors.white.withOpacity(0.85),
            fontSize: 16,
            height: 1.5,
          ),
        ),
        actions: [
          EnhancedHoverButton(
            label: 'Cool!',
            onPressed: () => Navigator.pop(context),
            isPrimary: true,
            icon: Icons.thumb_up_alt_rounded,
            customPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 12,
            ),
            customTextStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            customBorderRadius: BorderRadius.circular(18),
            customHoverGradient: const LinearGradient(
              colors: [Colors.pinkAccent, Colors.purpleAccent],
            ),
          ),
        ],
      ),
    );
  }
}

class EnhancedHoverButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
  final IconData? icon;
  final EdgeInsetsGeometry? customPadding;
  final TextStyle? customTextStyle;
  final BorderRadius? customBorderRadius;
  final Gradient? customHoverGradient;

  const EnhancedHoverButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
    this.icon,
    this.customPadding,
    this.customTextStyle,
    this.customBorderRadius,
    this.customHoverGradient,
  });

  @override
  State<EnhancedHoverButton> createState() => _EnhancedHoverButtonState();
}

class _EnhancedHoverButtonState extends State<EnhancedHoverButton>
    with TickerProviderStateMixin {
  bool _isHovering = false;
  late AnimationController _shimmerController;
  late AnimationController _scaleController;
  late Animation<double> _shimmerAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _shimmerAnimation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(parent: _scaleController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() => _isHovering = true);
        _scaleController.forward();
        _shimmerController.repeat();
      },
      onExit: (_) {
        setState(() => _isHovering = false);
        _scaleController.reverse();
        _shimmerController.stop();
        _shimmerController.reset();
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                padding:
                    widget.customPadding ??
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                decoration: BoxDecoration(
                  gradient: _isHovering
                      ? (widget.isPrimary
                            ? widget.customHoverGradient ??
                                  const LinearGradient(
                                    colors: [
                                      Colors.blueAccent,
                                      Colors.purpleAccent,
                                      Colors.cyanAccent,
                                    ],
                                  )
                            : LinearGradient(
                                colors: [Colors.white, Color(0xFFe0e7ff)],
                              ))
                      : LinearGradient(
                          colors: [
                            Colors.white.withOpacity(0.18),
                            Colors.white.withOpacity(0.12),
                          ],
                        ),
                  borderRadius:
                      widget.customBorderRadius ?? BorderRadius.circular(20),
                  border: Border.all(
                    color: _isHovering
                        ? Colors.white.withOpacity(0.7)
                        : Colors.white.withOpacity(0.3),
                    width: _isHovering ? 2 : 1.5,
                  ),
                  boxShadow: _isHovering
                      ? [
                          BoxShadow(
                            color: widget.isPrimary
                                ? Colors.blueAccent.withOpacity(0.5)
                                : Colors.white.withOpacity(0.4),
                            blurRadius: 25,
                            spreadRadius: 3,
                          ),
                          BoxShadow(
                            color: Colors.purpleAccent.withOpacity(0.3),
                            blurRadius: 40,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
                child: Stack(
                  children: [
                    // Enhanced Shimmer Effect
                    if (_isHovering)
                      AnimatedBuilder(
                        animation: _shimmerAnimation,
                        builder: (context, child) {
                          return ClipRRect(
                            borderRadius:
                                widget.customBorderRadius ??
                                BorderRadius.circular(20),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment(
                                    _shimmerAnimation.value - 1,
                                    0,
                                  ),
                                  end: Alignment(_shimmerAnimation.value, 0),
                                  colors: [
                                    Colors.transparent,
                                    Colors.white.withOpacity(0.4),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                    // Button Content
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(
                            widget.icon,
                            color: _isHovering
                                ? (widget.isPrimary
                                      ? Colors.white
                                      : Colors.black87)
                                : Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          widget.label,
                          style:
                              widget.customTextStyle ??
                              TextStyle(
                                color: _isHovering
                                    ? (widget.isPrimary
                                          ? Colors.white
                                          : Colors.black87)
                                    : Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                letterSpacing: 0.6,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
