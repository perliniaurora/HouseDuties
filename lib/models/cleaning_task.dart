// CLEANING TASK MODEL
class CleaningTask {
  final String name;
  final bool isCompleted;

  const CleaningTask({
    required this.name,
    this.isCompleted = false,
  });

  CleaningTask copyWith({
    String? name,
    bool? isCompleted,
  }) {
    return CleaningTask(
      name: name ?? this.name,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningTask.fromJson(Map<String, dynamic> json) {
    return CleaningTask(
      name: json['name'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}
