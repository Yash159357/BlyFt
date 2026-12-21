import 'dart:convert';
import 'dart:ui';

import 'package:blyft/controller/bloc/chat_bloc/chat_bloc.dart';
import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/models/chat_models.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import '../../l10n/app_localizations.dart';
import 'package:blyft/utils/logger.dart';

class ChatScreen extends StatefulWidget {
  final Article article;
  const ChatScreen({super.key, required this.article});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _fadeController, _slideController, _pulseController;
  late Animation<double> _fadeAnimation, _pulseAnimation;
  late Animation<Offset> _slideAnimation;
  bool _isComposing = false;
  final Set<int> _reportedMessages = {};

  @override
  void initState() {
    super.initState();
    Log.i('CHAT_SCREEN: Screen started for article: ${widget.article.title}',);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _sanitizeText(String? text) {
    if (text == null) return '';
    try {
      return utf8.decode(utf8.encode(text), allowMalformed: true);
    } catch (e) {
      return text.replaceAll(
        RegExp(r'[^\x20-\x7E\u00A0-\uD7FF\uE000-\uFFFD]'),
        '',
      );
    }
  }

  Future<void> _showReportDialog(int messageIndex) async {
    Log.i('CHAT_SCREEN: Report dialog opened for message index: $messageIndex',);
    // Persistent dialog-local state (declared outside StatefulBuilder)
    String? selectedOption;
    final TextEditingController customReasonController =
        TextEditingController();
    bool showCustomField = false;
    String customError = '';

    final appTheme = context.read<ThemeCubit>().currentTheme;
    final theme = Theme.of(context);

    // Await the dialog so we can dispose the controller afterwards.
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Helper to validate current custom text
            void validateCustom() {
              final text = customReasonController.text.trim();
              if (!showCustomField) {
                customError = '';
              } else if (text.isEmpty) {
                customError = AppLocalizations.of(context)!.pleaseEnterReason;
              } else if (text.length > 50) {
                customError = AppLocalizations.of(context)!.maxAllowed50Chars;
              } else {
                customError = '';
              }
            }

            final canSubmit =
                selectedOption != null &&
                (!showCustomField ||
                    (customReasonController.text.trim().isNotEmpty &&
                        customReasonController.text.trim().length <= 50));

            return Dialog(
              backgroundColor: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: theme.dividerColor.withValues(alpha: 0.2),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.reportContent,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context)!.selectReasonForReporting,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Radio options (uses the helper below)
                      ..._buildReportOptions(appTheme, theme, selectedOption, (
                        option,
                      ) {
                        setState(() {
                          selectedOption = option;
                          showCustomField = option == AppLocalizations.of(context)!.other;
                          if (!showCustomField) {
                            customReasonController.clear();
                            customError = '';
                          }
                        });
                      }),

                      const SizedBox(height: 12),

                      // Conditional custom field for "Other"
                      if (showCustomField) ...[
                        TextField(
                          controller: customReasonController,
                          maxLength: 50,
                          autofocus: true,
                          onChanged: (v) {
                            setState(() {
                              validateCustom();
                            });
                          },
                          decoration: InputDecoration(
                            hintText: AppLocalizations.of(context)!.pleaseSpecifyMax50,
                            errorText: customError.isEmpty ? null : customError,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: theme.dividerColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: appTheme.primaryColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              Log.i('CHAT_SCREEN: Report dialog cancelled',);
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              AppLocalizations.of(context)!.cancel,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed:
                                canSubmit
                                    ? () {
                                      _reportedMessages.add(messageIndex);
                                      final reason =
                                          showCustomField
                                              ? customReasonController.text
                                                  .trim()
                                              : selectedOption;
                                      Log.i('CHAT_SCREEN: Message reported - Reason: $reason',);
                                      Navigator.of(context).pop();
                                      // You can also forward `reason` to your backend here if needed.
                                      _showReportConfirmation(appTheme, theme);
                                    }
                                    : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  canSubmit
                                      ? appTheme.primaryColor
                                      : theme.disabledColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              AppLocalizations.of(context)!.submitReport,
                              style: TextStyle(
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    // Dispose controller after dialog closes
    customReasonController.dispose();
  }

  // RadioListTile-based options builder. Returns a list of widgets to be
  // inserted into the dialog. This supports accessibility and simplifies
  // the selection logic.
  List<Widget> _buildReportOptions(
    AppTheme appTheme,
    ThemeData theme,
    String? selectedOption,
    void Function(String) onOptionSelected,
  ) {
    final options = [
      AppLocalizations.of(context)!.bullyingHarassment,
      AppLocalizations.of(context)!.inaccurateInformation,
      AppLocalizations.of(context)!.offensiveContent,
      AppLocalizations.of(context)!.spam,
      AppLocalizations.of(context)!.other,
    ];

    return options.map((option) {
      return RadioListTile<String>(
        value: option,
        groupValue: selectedOption,
        onChanged: (val) {
          if (val != null) onOptionSelected(val);
        },
        title: Text(
          option,
          style: TextStyle(color: theme.colorScheme.onSurface),
        ),
        activeColor: appTheme.primaryColor,
        contentPadding: EdgeInsets.zero,
      );
    }).toList();
  }

  void _showReportConfirmation(AppTheme appTheme, ThemeData theme) {
    Log.i('CHAT_SCREEN: Report confirmation shown');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.thankYouForReport,
          style: TextStyle(color: theme.colorScheme.onPrimary),
        ),
        backgroundColor: appTheme.primaryColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.read<ThemeCubit>().currentTheme;
    final theme = Theme.of(context);

    // Read here: inherited widgets can't be looked up inside `create`.
    final lang = Localizations.localeOf(context).languageCode;

    return BlocProvider(
      create: (context) {
        Log.i('CHAT_SCREEN: Initializing chat');
        return ChatBloc()
          ..add(InitializeChat(article: widget.article, lang: lang));
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topLeft,
              radius: 1.5,
              colors: [
                appTheme.primaryColor.withAlpha((0.1 * 255).toInt()),
                theme.colorScheme.surface,
                appTheme.primaryColor.withAlpha((0.05 * 255).toInt()),
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                _buildGlassAppBar(appTheme),
                _buildFloatingArticleCard(appTheme),
                Expanded(child: _buildMessageList(appTheme)),
                _buildSuggestions(appTheme),
                _buildGlassInputField(appTheme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassAppBar(AppTheme appTheme) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final baseColor = isDarkMode ? Colors.white : Colors.black;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withAlpha((0.5 * 255).toInt()),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: baseColor.withAlpha((0.2 * 255).toInt())),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Row(
              children: [
                _buildGlassButton(
                  Icons.arrow_back_ios_new,
                  appTheme.primaryColor,
                  () {
                    Log.i('CHAT_SCREEN: Navigating back');
                    Navigator.pop(context);
                  },
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShaderMask(
                        shaderCallback:
                            (bounds) => LinearGradient(
                              colors: [
                                theme.colorScheme.onSurface,
                                appTheme.primaryColor,
                              ],
                            ).createShader(bounds),
                        child: Text(
                          AppLocalizations.of(context)!.newsAiAssistant,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context)!.poweredByGemini,
                        style: TextStyle(
                          color: appTheme.primaryColor.withAlpha(
                            (0.8 * 255).toInt(),
                          ),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                BlocBuilder<ChatBloc, ChatState>(
                  builder: (context, state) {
                    return _buildGlassButton(
                      Icons.delete_outline,
                      Colors.red,
                      () {
                        Log.i('CHAT_SCREEN: Clearing chat history');
                        context.read<ChatBloc>().add(ClearChat());
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassButton(IconData icon, Color color, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withAlpha((0.2 * 255).toInt()),
            color.withAlpha((0.1 * 255).toInt()),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha((0.3 * 255).toInt())),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingArticleCard(AppTheme appTheme) {
    final theme = Theme.of(context);
    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              appTheme.primaryColor.withAlpha((0.15 * 255).toInt()),
              appTheme.primaryColor.withAlpha((0.05 * 255).toInt()),
              theme.colorScheme.surface.withAlpha((0.5 * 255).toInt()),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: appTheme.primaryColor.withAlpha((0.3 * 255).toInt()),
          ),
          boxShadow: [
            BoxShadow(
              color: appTheme.primaryColor.withAlpha((0.2 * 255).toInt()),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        appTheme.primaryColor.withAlpha((0.4 * 255).toInt()),
                        appTheme.primaryColor.withAlpha((0.2 * 255).toInt()),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: appTheme.primaryColor.withAlpha(
                        (0.5 * 255).toInt(),
                      ),
                    ),
                  ),
                  child: Icon(
                    Icons.article,
                    color: appTheme.primaryColor,
                    size: 24,
                  ),
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.articleContext,
                        style: TextStyle(
                          color: appTheme.primaryColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Gap(6),
                      Text(
                        _sanitizeText(widget.article.title),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList(AppTheme appTheme) {
    return BlocConsumer<ChatBloc, ChatState>(
      listener: (context, state) {
        if (state is ChatLoaded) {
          Log.i(
            'CHAT_SCREEN: Chat loaded with ${state.chatWindow.conversations.length} conversations',
          );
          _scrollToBottom();
        } else if (state is MessageSending) {
          _scrollToBottom();
        }
      },
      builder: (context, state) {
        if (state is ChatLoaded) {
          return ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: state.chatWindow.conversations.length,
            itemBuilder: (context, index) {
              final conversation = state.chatWindow.conversations[index];
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: Duration(milliseconds: 400 + (index * 100)),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: 0.8 + (0.2 * value),
                    child: Opacity(
                      opacity: value,
                      child: Column(
                        children: [
                          _buildUserMessage(conversation.request, appTheme),
                          const Gap(16),
                          _buildAiMessage(
                            conversation.response,
                            appTheme,
                            messageIndex: index,
                            citations: conversation.citations,
                            stopped: conversation.stopped,
                          ),
                          const Gap(24),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        } else if (state is MessageSending) {
          return ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: state.chatWindow.conversations.length + 1,
            itemBuilder: (context, index) {
              if (index < state.chatWindow.conversations.length) {
                final conversation = state.chatWindow.conversations[index];
                return Column(
                  children: [
                    _buildUserMessage(conversation.request, appTheme),
                    const Gap(16),
                    _buildAiMessage(
                      conversation.response,
                      appTheme,
                      messageIndex: index,
                      citations: conversation.citations,
                      stopped: conversation.stopped,
                    ),
                    const Gap(24),
                  ],
                );
              } else {
                return Column(
                  children: [
                    _buildUserMessage(state.pendingMessage, appTheme),
                    const Gap(16),
                    if (state.partial.isEmpty)
                      _buildTypingIndicator(appTheme)
                    else
                      _buildAiMessage(
                        state.partial,
                        appTheme,
                        messageIndex: index,
                        streaming: true,
                      ),
                  ],
                );
              }
            },
          );
        } else if (state is ChatError) {
          Log.e('CHAT_SCREEN: Chat error occurred', state.message);
          return Center(
            child: Container(
              padding: const EdgeInsets.all(32),
              margin: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.red.withAlpha((0.15 * 255).toInt()),
                    Colors.red.withAlpha((0.05 * 255).toInt()),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.red.withAlpha((0.3 * 255).toInt()),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          Colors.red.withAlpha((0.3 * 255).toInt()),
                          Colors.red.withAlpha((0.1 * 255).toInt()),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 48,
                    ),
                  ),
                  const Gap(20),
                  Text(
                    AppLocalizations.of(context)!.somethingWentWrong,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Gap(8),
                  Text(
                    state.message,
                    style: TextStyle(color: Colors.red.shade300, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        } else if (state is ChatInitial) {
          Log.i('CHAT_SCREEN: Chat initialized, waiting for user input');
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  color: appTheme.primaryColor.withAlpha((0.5 * 255).toInt()),
                  size: 60,
                ),
                const Gap(20),
                Text(
                  AppLocalizations.of(context)!.startConversationAboutArticle,
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const Gap(10),
                Text(
                  AppLocalizations.of(context)!.chatHistoryWillAppearHere,
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      appTheme.primaryColor.withAlpha((0.2 * 255).toInt()),
                      appTheme.primaryColor.withAlpha((0.05 * 255).toInt()),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: CircularProgressIndicator(
                  color: appTheme.primaryColor,
                  strokeWidth: 3,
                ),
              ),
              const Gap(20),
              Text(
                AppLocalizations.of(context)!.initializingChat,
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withAlpha((0.7 * 255).toInt()),
                  fontSize: 16,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserMessage(String message, AppTheme appTheme) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(30 * (1 - value), 0),
          child: Transform.scale(
            scale: 0.9 + (0.1 * value),
            child: Opacity(
              opacity: value,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        appTheme.primaryColor,
                        appTheme.primaryColor.withAlpha((0.7 * 255).toInt()),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(6),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: appTheme.primaryColor.withAlpha(
                          (0.4 * 255).toInt(),
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Text(
                    _sanitizeText(message),
                    style: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAiMessage(
    String message,
    AppTheme appTheme, {
    required int messageIndex,
    List<ChatCitation> citations = const [],
    bool stopped = false,
    bool streaming = false,
  }) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final baseColor = isDarkMode ? Colors.white : Colors.black;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(-30 * (1 - value), 0),
          child: Transform.scale(
            scale: 0.9 + (0.1 * value),
            child: Opacity(
              opacity: value,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.8,
                  ),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.cardColor.withAlpha((0.8 * 255).toInt()),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                      bottomLeft: Radius.circular(6),
                      bottomRight: Radius.circular(24),
                    ),
                    border: Border.all(
                      color: baseColor.withAlpha((0.2 * 255).toInt()),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha((0.2 * 255).toInt()),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                colors: [
                                  appTheme.primaryColor.withAlpha(
                                    (0.4 * 255).toInt(),
                                  ),
                                  appTheme.primaryColor.withAlpha(
                                    (0.2 * 255).toInt(),
                                  ),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: appTheme.primaryColor.withAlpha(
                                  (0.5 * 255).toInt(),
                                ),
                              ),
                            ),
                            child: Icon(
                              Icons.auto_awesome,
                              color: appTheme.primaryColor,
                              size: 18,
                            ),
                          ),
                          const Gap(16),
                          Expanded(
                            child: SelectableText(
                              _sanitizeText(message.trimRight()) +
                                  (streaming ? ' ▍' : ''),
                              style: theme.textTheme.bodyLarge!.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (stopped)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            AppLocalizations.of(context)!.chatStopped,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      if (citations.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildCitations(citations, appTheme),
                      ],
                      const SizedBox(height: 12),
                      if (streaming)
                        const SizedBox.shrink()
                      else if (!_reportedMessages.contains(messageIndex))
                        Align(
                          alignment: Alignment.bottomRight,
                          child: PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert,
                              size: 18,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                            itemBuilder:
                                (BuildContext context) => [
                                  PopupMenuItem<String>(
                                    value: 'report',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.flag_outlined,
                                          size: 18,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          AppLocalizations.of(context)!.report,
                                          style: TextStyle(
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                            onSelected: (value) {
                              if (value == 'report') {
                                    Log.i('CHAT_SCREEN: Report option selected for message index: $messageIndex');
                                    _showReportDialog(messageIndex);
                              }
                            },
                          ),
                        )
                      else
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Icon(
                            Icons.flag,
                            size: 18,
                            color: Colors.orange,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTypingIndicator(AppTheme appTheme) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final baseColor = isDarkMode ? Colors.white : Colors.black;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(-30 * (1 - value), 0),
          child: Opacity(
            opacity: value,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.cardColor.withAlpha((0.8 * 255).toInt()),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: baseColor.withAlpha((0.2 * 255).toInt()),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha((0.2 * 255).toInt()),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            appTheme.primaryColor.withAlpha(
                              (0.4 * 255).toInt(),
                            ),
                            appTheme.primaryColor.withAlpha(
                              (0.2 * 255).toInt(),
                            ),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.smart_toy,
                        color: appTheme.primaryColor,
                        size: 18,
                      ),
                    ),
                    const Gap(16),
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _pulseAnimation.value,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              appTheme.primaryColor,
                            ),
                          ),
                        );
                      },
                    ),
                    const Gap(16),
                    ShaderMask(
                      shaderCallback:
                          (bounds) => LinearGradient(
                            colors: [
                              appTheme.primaryColor,
                              theme.colorScheme.onSurface,
                            ],
                          ).createShader(bounds),
                      child: Text(
                        AppLocalizations.of(context)!.thinking,
                        style: const TextStyle(
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGlassInputField(AppTheme appTheme) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final baseColor = isDarkMode ? Colors.white : Colors.black;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withAlpha((0.5 * 255).toInt()),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: baseColor.withAlpha((0.2 * 255).toInt())),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.2 * 255).toInt()),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  style: theme.textTheme.bodyLarge,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged:
                      (text) => setState(() => _isComposing = text.isNotEmpty),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.askAnythingAboutArticle,
                    hintStyle: TextStyle(
                      color: theme.colorScheme.onSurface.withAlpha(
                        (0.6 * 255).toInt(),
                      ),
                    ),
                    prefixIcon: Icon(
                      Icons.auto_awesome_outlined,
                      color: appTheme.primaryColor.withAlpha(
                        (0.8 * 255).toInt(),
                      ),
                      size: 22,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                  ),
                ),
              ),
              const Gap(8),
              BlocBuilder<ChatBloc, ChatState>(
                builder: (context, state) {
                  final isLoading = state is MessageSending;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    decoration: BoxDecoration(
                      gradient:
                          _isComposing && !isLoading
                              ? LinearGradient(
                                colors: [
                                  appTheme.primaryColor,
                                  appTheme.primaryColor.withAlpha(
                                    (0.7 * 255).toInt(),
                                  ),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                              : LinearGradient(
                                colors: [
                                  theme.disabledColor.withAlpha(
                                    (0.3 * 255).toInt(),
                                  ),
                                  theme.disabledColor.withAlpha(
                                    (0.1 * 255).toInt(),
                                  ),
                                ],
                              ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow:
                          _isComposing && !isLoading
                              ? [
                                BoxShadow(
                                  color: appTheme.primaryColor.withAlpha(
                                    (0.4 * 255).toInt(),
                                  ),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                ),
                              ]
                              : null,
                    ),
                    child: IconButton(
                      tooltip:
                          isLoading
                              ? AppLocalizations.of(context)!.chatStop
                              : null,
                      icon:
                          isLoading
                              ? Icon(
                                Icons.stop_rounded,
                                color: theme.colorScheme.onSurface,
                                size: 24,
                              )
                              : Icon(
                                Icons.send_rounded,
                                color:
                                    _isComposing
                                        ? theme.colorScheme.onPrimary
                                        : theme.disabledColor,
                                size: 24,
                              ),
                      onPressed:
                          isLoading
                              ? () => context.read<ChatBloc>().add(
                                StopGeneration(),
                              )
                              : _isComposing
                              ? () {
                                final message = _controller.text.trim();
                                if (message.isNotEmpty) {
                                  Log.i('CHAT_SCREEN: Sending message');
                                  FocusScope.of(context).unfocus();
                                  context.read<ChatBloc>().add(
                                    SendMessage(message: message),
                                  );
                                  _controller.clear();
                                  setState(() => _isComposing = false);
                                }
                              }
                              : null,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Numbered source chips; tapping opens the publisher's page.
  Widget _buildCitations(List<ChatCitation> citations, AppTheme appTheme) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in citations)
          ActionChip(
            visualDensity: VisualDensity.compact,
            avatar: CircleAvatar(
              backgroundColor: appTheme.primaryColor,
              child: Text(
                '${c.n}',
                style: const TextStyle(fontSize: 10, color: Colors.white),
              ),
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                c.sourceName.isNotEmpty ? c.sourceName : c.title,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ),
            tooltip: c.title,
            onPressed: () => _openSource(c.url),
          ),
      ],
    );
  }

  Future<void> _openSource(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      Log.w('CHAT_SCREEN: could not open source: $e');
    }
  }

  String _actionLabel(ChatAction a) {
    final l10n = AppLocalizations.of(context)!;
    switch (a.key) {
      case 'summarize':
        return l10n.chatActionSummarize;
      case 'eli15':
        return l10n.chatActionEli15;
      case 'key_facts':
        return l10n.chatActionKeyFacts;
      case 'timeline':
        return l10n.chatActionTimeline;
      case 'both_sides':
        return l10n.chatActionBothSides;
      case 'translate':
        return l10n.chatActionTranslate;
      default:
        return a.label;
    }
  }

  /// Follow-up questions after an answer; quick actions before the first one.
  Widget _buildSuggestions(AppTheme appTheme) {
    return BlocBuilder<ChatBloc, ChatState>(
      builder: (context, state) {
        if (state is! ChatLoaded) return const SizedBox.shrink();
        final followUps = state.followUps;
        final chips = <Widget>[];
        if (followUps.isNotEmpty) {
          for (final q in followUps) {
            chips.add(_suggestionChip(
              q,
              Icons.subdirectory_arrow_right,
              appTheme,
              () => context.read<ChatBloc>().add(SendMessage(message: q)),
            ));
          }
        }
        final usedActions = {
          for (final c in state.chatWindow.conversations)
            if (c.action != null) c.action,
        };
        for (final a in state.actions) {
          if (usedActions.contains(a.key)) continue;
          final label = _actionLabel(a);
          chips.add(_suggestionChip(
            label,
            Icons.bolt,
            appTheme,
            () => context.read<ChatBloc>().add(
              SendMessage(message: label, action: a.key),
            ),
          ));
        }
        if (chips.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: chips.length,
            separatorBuilder: (_, __) => const Gap(8),
            itemBuilder: (_, i) => chips[i],
          ),
        );
      },
    );
  }

  Widget _suggestionChip(
    String label,
    IconData icon,
    AppTheme appTheme,
    VoidCallback onTap,
  ) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: appTheme.primaryColor),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Text(label, overflow: TextOverflow.ellipsis),
      ),
      side: BorderSide(color: appTheme.primaryColor.withAlpha(90)),
      onPressed: onTap,
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        Log.i('CHAT_SCREEN: Scrolling to bottom');
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }
}
