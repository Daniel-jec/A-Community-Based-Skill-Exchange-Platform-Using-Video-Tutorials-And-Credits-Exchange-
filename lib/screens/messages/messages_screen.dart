import 'package:flutter/material.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _searchController = TextEditingController();

  final List<Conversation> conversations = [
    Conversation(
      name: 'Alex',
      initials: 'A',
      lastMessage: 'Are you available to teach Flutter?',
      time: '2 min',
      unread: 2,
      online: true,
      messages: [
        ChatMessage(
          text: 'Hey Joseph! I saw that you teach Flutter.',
          isMe: false,
          time: '1:42 PM',
        ),
        ChatMessage(
          text: 'Yes! I can help you with Flutter.',
          isMe: true,
          time: '1:44 PM',
        ),
        ChatMessage(
          text: 'Are you available to teach Flutter?',
          isMe: false,
          time: '1:45 PM',
        ),
      ],
    ),
    Conversation(
      name: 'Sarah',
      initials: 'S',
      lastMessage: 'Thanks! That resource was really useful.',
      time: '1 hr',
      unread: 0,
      online: true,
      messages: [
        ChatMessage(
          text: 'Hi Joseph!',
          isMe: false,
          time: '12:20 PM',
        ),
        ChatMessage(
          text: 'Hey Sarah, how is your Python learning going?',
          isMe: true,
          time: '12:22 PM',
        ),
        ChatMessage(
          text: 'Much better now. Thanks for the resources!',
          isMe: false,
          time: '12:25 PM',
        ),
        ChatMessage(
          text: 'Thanks! That resource was really useful.',
          isMe: false,
          time: '12:27 PM',
        ),
      ],
    ),
    Conversation(
      name: 'David',
      initials: 'D',
      lastMessage: 'Let me know when you want to start.',
      time: 'Yesterday',
      unread: 0,
      online: false,
      messages: [
        ChatMessage(
          text: 'Would you like to exchange skills?',
          isMe: false,
          time: 'Yesterday',
        ),
        ChatMessage(
          text: 'Definitely. I would like to learn UI design.',
          isMe: true,
          time: 'Yesterday',
        ),
        ChatMessage(
          text: 'Let me know when you want to start.',
          isMe: false,
          time: 'Yesterday',
        ),
      ],
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Conversation> get filteredConversations {
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return conversations;
    }

    return conversations.where((conversation) {
      return conversation.name.toLowerCase().contains(query) ||
          conversation.lastMessage.toLowerCase().contains(query);
    }).toList();
  }

  void _openChat(Conversation conversation) {
    setState(() {
      conversation.unread = 0;
    });

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversation: conversation,
        ),
      ),
    ).then((_) {
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleConversations = filteredConversations;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  14,
                  0,
                  14,
                  100,
                ),
                children: [
                  _buildSearchBar(),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent Messages',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF172033),
                          ),
                        ),
                      ),
                      Text(
                        '${conversations.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF7A8494),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (visibleConversations.isEmpty)
                    _buildEmptyState()
                  else
                    ...visibleConversations.map(
                      (conversation) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ConversationTile(
                          conversation: conversation,
                          onTap: () => _openChat(conversation),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F0FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF1769E0),
              size: 24,
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Messages',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF172033),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Connect with your learning partners.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7A8494),
                  ),
                ),
              ],
            ),
          ),

          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.edit_outlined,
              color: Color(0xFF172033),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) {
          setState(() {});
        },
        decoration: const InputDecoration(
          prefixIcon: Icon(
            Icons.search,
            color: Color(0xFF7A8494),
          ),
          hintText: 'Search conversations...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: Color(0xFF9AA3B2),
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            vertical: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.symmetric(
        horizontal: 30,
        vertical: 50,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 50,
            color: Color(0xFF1769E0),
          ),
          SizedBox(height: 14),
          Text(
            'No conversations found',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF172033),
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Try searching for another person.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF7A8494),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.conversation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 27,
                    backgroundColor: const Color(0xFFE6F0FF),
                    child: Text(
                      conversation.initials,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1769E0),
                      ),
                    ),
                  ),

                  if (conversation.online)
                    Positioned(
                      right: 0,
                      bottom: 1,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF172033),
                            ),
                          ),
                        ),
                        Text(
                          conversation.time,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: conversation.unread > 0
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: conversation.unread > 0
                                ? const Color(0xFF1769E0)
                                : const Color(0xFF9AA3B2),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: conversation.unread > 0
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: conversation.unread > 0
                                  ? const Color(0xFF445166)
                                  : const Color(0xFF7A8494),
                            ),
                          ),
                        ),

                        if (conversation.unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: Color(0xFF1769E0),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${conversation.unread}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final Conversation conversation;

  const ChatScreen({
    super.key,
    required this.conversation,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController =
      TextEditingController();

  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();

    if (text.isEmpty) {
      return;
    }

    setState(() {
      widget.conversation.messages.add(
        ChatMessage(
          text: text,
          isMe: true,
          time: _currentTime(),
        ),
      );

      _messageController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _currentTime() {
    final now = TimeOfDay.now();

    final hour = now.hourOfPeriod == 0
        ? 12
        : now.hourOfPeriod;

    final minute = now.minute.toString().padLeft(2, '0');

    final period = now.period == DayPeriod.am ? 'AM' : 'PM';

    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final conversation = widget.conversation;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172033),
        titleSpacing: 0,
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE6F0FF),
                  child: Text(
                    conversation.initials,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1769E0),
                    ),
                  ),
                ),

                if (conversation.online)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(width: 10),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conversation.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  conversation.online
                      ? 'Online'
                      : 'Offline',
                  style: TextStyle(
                    fontSize: 11,
                    color: conversation.online
                        ? const Color(0xFF22A653)
                        : const Color(0xFF9AA3B2),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.more_vert,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(
                  16,
                  20,
                  16,
                  20,
                ),
                itemCount: conversation.messages.length,
                itemBuilder: (context, index) {
                  final message = conversation.messages[index];

                  return _MessageBubble(
                    message: message,
                  );
                },
              ),
            ),

            _buildMessageInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        12,
        10,
        12,
        12,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.add,
              color: Color(0xFF1769E0),
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: TextField(
              controller: _messageController,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: 'Type a message...',
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF9AA3B2),
                ),
                filled: true,
                fillColor: const Color(0xFFF5F7FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 12,
                ),
              ),
            ),
          ),

          const SizedBox(width: 8),

          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFF1769E0),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: message.isMe
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(
          14,
          10,
          12,
          8,
        ),
        decoration: BoxDecoration(
          color: message.isMe
              ? const Color(0xFF1769E0)
              : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(17),
            topRight: const Radius.circular(17),
            bottomLeft: Radius.circular(
              message.isMe ? 17 : 4,
            ),
            bottomRight: Radius.circular(
              message.isMe ? 4 : 17,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message.text,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: message.isMe
                      ? Colors.white
                      : const Color(0xFF26354D),
                ),
              ),
            ),

            const SizedBox(height: 4),

            Text(
              message.time,
              style: TextStyle(
                fontSize: 9,
                color: message.isMe
                    ? Colors.white.withValues(alpha: 0.75)
                    : const Color(0xFF9AA3B2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Conversation {
  final String name;
  final String initials;
  final String lastMessage;
  final String time;
  final bool online;
  int unread;
  final List<ChatMessage> messages;

  Conversation({
    required this.name,
    required this.initials,
    required this.lastMessage,
    required this.time,
    required this.unread,
    required this.online,
    required this.messages,
  });
}

class ChatMessage {
  final String text;
  final bool isMe;
  final String time;

  ChatMessage({
    required this.text,
    required this.isMe,
    required this.time,
  });
}