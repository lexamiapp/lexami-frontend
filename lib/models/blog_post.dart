import 'package:cloud_firestore/cloud_firestore.dart';

class BlogPost {
  final String id;
  final String authorId;
  final String authorName;
  final String authorRole;
  final String title;
  final String content;
  final String category;
  final List<String> tags;
  final DateTime createdAt;
  final bool isApproved;
  final String? rejectionReason;
  final String? coverImageUrl;

  BlogPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorRole = '',
    required this.title,
    required this.content,
    this.category = 'General',
    this.tags = const [],
    required this.createdAt,
    this.isApproved = false,
    this.rejectionReason,
    this.coverImageUrl,
  });

  int get estimatedReadMins => ((content.split(' ').length / 200).ceil()).clamp(1, 60);

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'authorName': authorName,
      'authorRole': authorRole,
      'title': title,
      'content': content,
      'category': category,
      'tags': tags,
      'createdAt': Timestamp.fromDate(createdAt),
      'isApproved': isApproved,
      'rejectionReason': rejectionReason,
      'coverImageUrl': coverImageUrl,
    };
  }

  factory BlogPost.fromMap(Map<String, dynamic> map, String id) {
    return BlogPost(
      id: id,
      authorId: map['authorId'] ?? '',
      authorName: map['authorName'] ?? '',
      authorRole: map['authorRole'] ?? '',
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      category: map['category'] ?? 'General',
      tags: List<String>.from(map['tags'] ?? []),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isApproved: map['isApproved'] ?? false,
      rejectionReason: map['rejectionReason'],
      coverImageUrl: map['coverImageUrl'],
    );
  }
}
