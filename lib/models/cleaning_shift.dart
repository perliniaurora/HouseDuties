// WEEKLY SCHEDULE MODEL
class CleaningShift {
  final String task;
  final String room;
  final String assignedTo;
  final String assignedToUid;
  final bool isCompleted;
  final String exchangeRevision;

  bool get isUnassigned =>
      assignedToUid.trim().isEmpty && assignedTo.trim().isEmpty;

  String get assigneeLabel => isUnassigned ? 'Unassigned' : assignedTo;

  String get scheduleSubtitle {
    if (isUnassigned && !isCompleted) {
      final message = 'Unassigned — waiting for an available roommate.';
      return task.isEmpty ? message : '$task\n$message';
    }
    return task.isEmpty
        ? 'Assigned to: $assigneeLabel'
        : 'Assigned to: $assigneeLabel - $task';
  }

  const CleaningShift({
    this.task = '',
    required this.room,
    required this.assignedTo,
    this.assignedToUid = '',
    this.isCompleted = false,
    this.exchangeRevision = '',
  });

  CleaningShift copyWith({
    String? task,
    String? room,
    String? assignedTo,
    String? assignedToUid,
    bool? isCompleted,
    String? exchangeRevision,
  }) {
    final changed =
        (task != null && task != this.task) ||
        (room != null && room != this.room) ||
        (assignedTo != null && assignedTo != this.assignedTo) ||
        (assignedToUid != null && assignedToUid != this.assignedToUid) ||
        (isCompleted != null && isCompleted != this.isCompleted);
    return CleaningShift(
      exchangeRevision:
          exchangeRevision ?? (changed ? '' : this.exchangeRevision),
      task: task ?? this.task,
      room: room ?? this.room,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToUid: assignedToUid ?? this.assignedToUid,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'task': task,
      'room': room,
      'assignedTo': assignedTo,
      'assignedToUid': assignedToUid,
      'isCompleted': isCompleted,
      if (exchangeRevision.isNotEmpty) 'exchangeRevision': exchangeRevision,
    };
  }

  factory CleaningShift.fromJson(Map<String, dynamic> json) {
    return CleaningShift(
      task: json['task'] as String? ?? '',
      room: json['room'] as String? ?? '',
      assignedTo: json['assignedTo'] as String? ?? '',
      assignedToUid: json['assignedToUid'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
      exchangeRevision: json['exchangeRevision'] as String? ?? '',
    );
  }
}
