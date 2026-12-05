import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/editorial_illustrations.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authStateProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final brightness = theme.brightness;

    return Scaffold(
      backgroundColor: palette.warmCream,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 600;
          final isShort = constraints.maxHeight < 700;
          final horizontalPadding = isCompact ? 20.0 : 32.0;
          final heroWidth = isShort ? 216.0 : 260.0;
          final heroHeight = isShort ? 132.0 : 160.0;
          final heroUpperHeight = isShort ? 86.0 : 104.0;
          final heroLowerOverlap = heroHeight - heroUpperHeight;

          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ColoredBox(
                    key: const Key('login-upper-band'),
                    color: palette.canvas,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          isShort ? 8 : (isCompact ? 12 : 20),
                          horizontalPadding,
                          heroUpperHeight + (isShort ? 4 : (isCompact ? 12 : 16)),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                key: const Key('theme-toggle'),
                                tooltip: brightness == Brightness.dark
                                    ? 'Lichte modus'
                                    : 'Donkere modus',
                                icon: Icon(
                                  brightness == Brightness.dark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined,
                                ),
                                onPressed: () => ref
                                    .read(themeModeProvider.notifier)
                                    .toggle(brightness),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 48,
                                vertical: isShort ? 4 : 8,
                              ),
                              child: Text(
                                'trektrack',
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontSize: isCompact || isShort ? 32 : 38,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.4,
                                  height: 1.05,
                                  color: palette.ink,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ColoredBox(
                    key: const Key('login-lower-band'),
                    color: palette.warmCream,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              heroLowerOverlap +
                                  (isShort ? 10 : (isCompact ? 16 : 20)),
                              horizontalPadding,
                              isShort ? 20 : (isCompact ? 32 : 48),
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Card(
                                  color: palette.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.cardRadius,
                                    ),
                                    side: BorderSide(
                                      color: palette.borderWarm,
                                      width: 1,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(
                                      isShort ? 20 : (isCompact ? 24 : 28),
                                    ),
                                    child: Form(
                                      key: _formKey,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            'Log in met je account',
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(color: palette.ink),
                                            textAlign: TextAlign.center,
                                          ),
                                          SizedBox(height: isShort ? 16 : 24),
                                          TextFormField(
                                            key: const Key('login-email'),
                                            controller: _emailController,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                            autofillHints: const [
                                              AutofillHints.email,
                                            ],
                                            textInputAction:
                                                TextInputAction.next,
                                            decoration: const InputDecoration(
                                              labelText: 'E-mailadres',
                                              prefixIcon: Icon(
                                                Icons.email_outlined,
                                              ),
                                            ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.trim().isEmpty) {
                                                return 'Vul je e-mailadres in.';
                                              }
                                              return null;
                                            },
                                          ),
                                          SizedBox(height: isShort ? 12 : 16),
                                          TextFormField(
                                            key: const Key('login-password'),
                                            controller: _passwordController,
                                            obscureText: true,
                                            autofillHints: const [
                                              AutofillHints.password,
                                            ],
                                            textInputAction:
                                                TextInputAction.done,
                                            onFieldSubmitted: (_) => _submit(),
                                            decoration: const InputDecoration(
                                              labelText: 'Wachtwoord',
                                              prefixIcon: Icon(
                                                Icons.lock_outline,
                                              ),
                                            ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.isEmpty) {
                                                return 'Vul je wachtwoord in.';
                                              }
                                              return null;
                                            },
                                          ),
                                          if (auth.error != null) ...[
                                            SizedBox(height: isShort ? 12 : 16),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: palette.negative.surface,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  AppTheme.inputRadius,
                                                ),
                                                border: Border.all(
                                                  color: palette.negative.mid,
                                                  width: 1,
                                                ),
                                              ),
                                              child: Text(
                                                auth.error!,
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  color: palette.negative.ink,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ],
                                          SizedBox(height: isShort ? 16 : 24),
                                          FilledButton(
                                            key: const Key('login-submit'),
                                            onPressed: auth.isSubmitting
                                                ? null
                                                : _submit,
                                            child: auth.isSubmitting
                                                ? SizedBox(
                                                    height: 20,
                                                    width: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: palette
                                                          .onStructuralCta,
                                                    ),
                                                  )
                                                : const Text('Inloggen'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: -heroUpperHeight,
                          child: EditorialIllustration.loginHero(
                            width: heroWidth,
                            height: heroHeight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
