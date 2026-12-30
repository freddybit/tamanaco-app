import 'package:flutter/material.dart';

/// Brief splash screen rendered while [AuthViewModel.restoreSession] checks
/// the encrypted JWT stored on device.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Image.asset(
                'assets/images/tamanaco_logo.png',
                width: 140,
                fit: BoxFit.contain,
                semanticLabel: 'Logo Tamanaco Asociación Deportiva',
              ),
              const SizedBox(height: 16),
              Text(
                'Tamanaco Tennis',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
