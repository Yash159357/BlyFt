import 'dart:convert';
import 'dart:math' as math;

import 'package:blyft/controller/bloc/chat_bloc/chat_bloc.dart';
import 'package:blyft/models/chat_models.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:blyft/models/article_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
  late AnimationController _pulseController;
  bool _isComposing = false;
  final Set<int> _reportedMessages = {};

  @override
  void initState() {
    super.initState();
    Log.i('CHAT_SCREEN: Screen started for article: ${widget.article.title}');
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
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
    Log.i('CHAT_SCREEN: Report dialog opened for message index: $messageIndex');
    String? selectedOption;
    final TextEditingController customReasonController =
        TextEditingController();
    bool showCustomField = false;
    String customError = '';

    final p = AuthPalette.of(context);
    final brand = brandOf(context);

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final l10n = AppLocalizations.of(context)!;

            void validateCustom() {
              final text = customReasonController.text.trim();
              if (!showCustomField) {
                customError = '';
              } else if (text.isEmpty) {
                customError = l10n.pleaseEnterReason;
              } else if (text.length > 50) {
                customError = l10n.maxAllowed50Chars;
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
              backgroundColor: p.panelTop,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: p.fieldBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.reportContent,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.selectReasonForReporting,
                        style: TextStyle(fontSize: 14, color: p.mutedText),
                      ),
                      const SizedBox(height: 12),
                      ..._buildReportOptions(p, brand, selectedOption, (
                        option,
                      ) {
                        setState(() {
                          selectedOption = option;
                          showCustomField = option == l10n.other;
                          if (!showCustomField) {
                            customReasonController.clear();
                            customError = '';
                          }
                        });
                      }),
                      if (showCustomField) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: customReasonController,
                          maxLength: 50,
                          autofocus: true,
                          cursorColor: brand,
                          style: TextStyle(color: p.text),
                          onChanged: (v) => setState(validateCustom),
                          decoration: InputDecoration(
                            hintText: l10n.pleaseSpecifyMax50,
                            hintStyle: TextStyle(color: p.hint),
                            errorText: customError.isEmpty ? null : customError,
                            filled: true,
                            fillColor: p.fieldFill,
                            counterStyle: TextStyle(color: p.mutedText),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: p.fieldBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: p.fieldBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: brand),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              Log.i('CHAT_SCREEN: Report dialog cancelled');
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              l10n.cancel,
                              style: TextStyle(
                                color: p.mutedText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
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
                                      Log.i(
                                        'CHAT_SCREEN: Message reported - Reason: $reason',
                                      );
                                      Navigator.of(context).pop();
                                      _showReportConfirmation();
                                    }
                                    : null,
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: brand,
                              foregroundColor: onBrand,
                              disabledBackgroundColor: p.disabledFill,
                              disabledForegroundColor: p.disabledText,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              l10n.submitReport,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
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

    customReasonController.dispose();
  }

  List<Widget> _buildReportOptions(
    AuthPalette p,
    Color brand,
    String? selectedOption,
    void Function(String) onOptionSelected,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final options = [
      l10n.bullyingHarassment,
      l10n.inaccurateInformation,
      l10n.offensiveContent,
      l10n.spam,
      l10n.other,
    ];

    return options.map((option) {
      return RadioListTile<String>(
        value: option,
        groupValue: selectedOption,
        onChanged: (val) {
          if (val != null) onOptionSelected(val);
        },
        title: Text(option, style: TextStyle(color: p.text, fontSize: 15)),
        activeColor: brand,
        contentPadding: EdgeInsets.zero,
        dense: true,
      );
    }).toList();
  }

  void _showReportConfirmation() {
    Log.i('CHAT_SCREEN: Report confirmation shown');
    final p = AuthPalette.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)!.thankYouForReport,
          style: TextStyle(color: p.bgStart, fontWeight: FontWeight.w600),
        ),
        backgroundColor: p.text,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    // Read here: inherited widgets can't be looked up inside `create`.
    final lang = Localizations.localeOf(context).languageCode;

    return BlocProvider(
      create: (context) {
        Log.i('CHAT_SCREEN: Initializing chat');
        return ChatBloc()
          ..add(InitializeChat(article: widget.article, lang: lang));
      },
      child: Scaffold(
        backgroundColor: p.bgStart,
        resizeToAvoidBottomInset: true,
        body: OnboardingBackground(
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(p),
                _buildArticleCard(p),
                Expanded(child: _buildMessageList(p)),
                _buildSuggestions(p),
                _buildInputField(p),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AuthPalette p) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        children: [
          ScreenBackButton(
            onTap: () {
              Log.i('CHAT_SCREEN: Navigating back');
              Navigator.pop(context);
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.newsAiAssistant,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  l10n.poweredByGemini,
                  style: TextStyle(fontSize: 12, color: p.mutedText),
                ),
              ],
            ),
          ),
          Builder(
            builder:
                (context) => ScreenIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip:
                      MaterialLocalizations.of(context).deleteButtonTooltip,
                  onTap: () {
                    Log.i('CHAT_SCREEN: Clearing chat history');
                    context.read<ChatBloc>().add(ClearChat());
                  },
                ),
          ),
        ],
      ),
    );
  }

  /// The story being discussed: a quiet card with an accent edge.
  Widget _buildArticleCard(AuthPalette p) {
    final brand = brandOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Container(
        decoration: BoxDecoration(
          color: p.fieldFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.fieldBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: brand),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(
                          context,
                        )!.articleContext.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: p.mutedText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _sanitizeText(widget.article.title),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: p.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList(AuthPalette p) {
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            itemCount: state.chatWindow.conversations.length,
            itemBuilder: (context, index) {
              final conversation = state.chatWindow.conversations[index];
              return Column(
                children: [
                  _buildUserMessage(conversation.request, p),
                  const SizedBox(height: 12),
                  _buildAiMessage(
                    conversation.response,
                    p,
                    messageIndex: index,
                    citations: conversation.citations,
                    stopped: conversation.stopped,
                  ),
                  const SizedBox(height: 20),
                ],
              );
            },
          );
        } else if (state is MessageSending) {
          return ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            itemCount: state.chatWindow.conversations.length + 1,
            itemBuilder: (context, index) {
              if (index < state.chatWindow.conversations.length) {
                final conversation = state.chatWindow.conversations[index];
                return Column(
                  children: [
                    _buildUserMessage(conversation.request, p),
                    const SizedBox(height: 12),
                    _buildAiMessage(
                      conversation.response,
                      p,
                      messageIndex: index,
                      citations: conversation.citations,
                      stopped: conversation.stopped,
                    ),
                    const SizedBox(height: 20),
                  ],
                );
              }
              return Column(
                children: [
                  _buildUserMessage(state.pendingMessage, p),
                  const SizedBox(height: 12),
                  if (state.partial.isEmpty)
                    _buildTypingIndicator(p)
                  else
                    _buildAiMessage(
                      state.partial,
                      p,
                      messageIndex: index,
                      streaming: true,
                    ),
                ],
              );
            },
          );
        } else if (state is ChatError) {
          Log.e('CHAT_SCREEN: Chat error occurred', state.message);
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: AuthPalette.error,
                    size: 36,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    AppLocalizations.of(context)!.somethingWentWrong,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    state.message,
                    style: TextStyle(
                      color: p.mutedText,
                      fontSize: 14,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        } else if (state is ChatInitial) {
          Log.i('CHAT_SCREEN: Chat initialized, waiting for user input');
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: p.iconIdle,
                    size: 40,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context)!.startConversationAboutArticle,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppLocalizations.of(context)!.chatHistoryWillAppearHere,
                    style: TextStyle(color: p.mutedText, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  color: brandOf(context),
                  strokeWidth: 2.5,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context)!.initializingChat,
                style: TextStyle(color: p.mutedText, fontSize: 14),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserMessage(String message, AuthPalette p) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: brandOf(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(
          _sanitizeText(message),
          style: const TextStyle(
            color: onBrand,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildAiMessage(
    String message,
    AuthPalette p, {
    required int messageIndex,
    List<ChatCitation> citations = const [],
    bool stopped = false,
    bool streaming = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final reported = _reportedMessages.contains(messageIndex);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.86,
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: p.fieldFill,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: p.fieldBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              _sanitizeText(message.trimRight()) + (streaming ? ' ▍' : ''),
              style: TextStyle(fontSize: 15, height: 1.5, color: p.text),
            ),
            if (stopped)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.chatStopped,
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: p.mutedText,
                  ),
                ),
              ),
            if (citations.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildCitations(citations, p),
            ],
            if (!streaming)
              Align(
                alignment: Alignment.centerRight,
                child:
                    reported
                        ? Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.flag_rounded,
                            size: 16,
                            color: AuthPalette.warning,
                          ),
                        )
                        : PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(32, 28),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          iconSize: 18,
                          tooltip:
                              MaterialLocalizations.of(context).showMenuTooltip,
                          icon: Icon(
                            Icons.more_horiz_rounded,
                            size: 18,
                            color: p.iconIdle,
                          ),
                          color: p.panelTop,
                          surfaceTintColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: p.fieldBorder),
                          ),
                          itemBuilder:
                              (context) => [
                                PopupMenuItem<String>(
                                  value: 'report',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.flag_outlined,
                                        size: 18,
                                        color: p.text,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        l10n.report,
                                        style: TextStyle(color: p.text),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                          onSelected: (value) {
                            if (value == 'report') {
                              Log.i(
                                'CHAT_SCREEN: Report option selected for message index: $messageIndex',
                              );
                              _showReportDialog(messageIndex);
                            }
                          },
                        ),
              )
            else
              const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  /// Three soft dots while the answer is on its way.
  Widget _buildTypingIndicator(AuthPalette p) {
    final brand = brandOf(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: p.fieldFill,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: p.fieldBorder),
        ),
        child: Semantics(
          label: AppLocalizations.of(context)!.thinking,
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: EdgeInsets.only(right: i < 2 ? 5 : 0),
                      child: Opacity(
                        opacity:
                            0.25 +
                            0.75 *
                                math.max(
                                  0,
                                  math.sin(
                                    math.pi *
                                        (((_pulseController.value * 1.0) +
                                                (2 - i) * 0.18) %
                                            1.0),
                                  ),
                                ),
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: brand,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInputField(AuthPalette p) {
    final brand = brandOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        decoration: BoxDecoration(
          color: p.fieldFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isComposing ? p.fieldBorderFilled : p.fieldBorder,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                style: TextStyle(color: p.text, fontSize: 15),
                cursorColor: brand,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged:
                    (text) =>
                        setState(() => _isComposing = text.trim().isNotEmpty),
                decoration: InputDecoration(
                  hintText:
                      AppLocalizations.of(context)!.askAnythingAboutArticle,
                  hintStyle: TextStyle(color: p.hint, fontSize: 15),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 8),
            BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) {
                final isLoading = state is MessageSending;
                final canSend = _isComposing && !isLoading;
                final active = canSend || isLoading;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: active ? brand : p.disabledFill,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap:
                          isLoading
                              ? () =>
                                  context.read<ChatBloc>().add(StopGeneration())
                              : canSend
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
                      child: Tooltip(
                        message:
                            isLoading
                                ? AppLocalizations.of(context)!.chatStop
                                : '',
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            isLoading
                                ? Icons.stop_rounded
                                : Icons.arrow_upward_rounded,
                            size: 22,
                            color: active ? onBrand : p.disabledText,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Numbered source chips; tapping opens the publisher's page.
  Widget _buildCitations(List<ChatCitation> citations, AuthPalette p) {
    final brand = brandOf(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in citations)
          Tooltip(
            message: c.title,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _openSource(c.url),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.fieldBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: brand,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${c.n}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: onBrand,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Text(
                        c.sourceName.isNotEmpty ? c.sourceName : c.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
  Widget _buildSuggestions(AuthPalette p) {
    return BlocBuilder<ChatBloc, ChatState>(
      builder: (context, state) {
        if (state is! ChatLoaded) return const SizedBox.shrink();
        final chips = <Widget>[];
        for (final q in state.followUps) {
          chips.add(
            _suggestionChip(
              q,
              Icons.subdirectory_arrow_right_rounded,
              () => context.read<ChatBloc>().add(SendMessage(message: q)),
            ),
          );
        }
        final usedActions = {
          for (final c in state.chatWindow.conversations)
            if (c.action != null) c.action,
        };
        for (final a in state.actions) {
          if (usedActions.contains(a.key)) continue;
          final label = _actionLabel(a);
          chips.add(
            _suggestionChip(
              label,
              Icons.bolt_rounded,
              () => context.read<ChatBloc>().add(
                SendMessage(message: label, action: a.key),
              ),
            ),
          );
        }
        if (chips.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => chips[i],
          ),
        );
      },
    );
  }

  Widget _suggestionChip(String label, IconData icon, VoidCallback onTap) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: ChoicePill(
        label: label,
        selected: false,
        icon: icon,
        onTap: onTap,
      ),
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
