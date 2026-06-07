class Question {
  final int id;
  final String question;
  final String description;
  final QuestionType type;
  final List<Option>? options;
  final int? sliderMin;
  final int? sliderMax;
  final List<String>? sliderLabels;

  Question({
    required this.id,
    required this.question,
    required this.description,
    required this.type,
    this.options,
    this.sliderMin,
    this.sliderMax,
    this.sliderLabels,
  });
}

class Option {
  final String text;
  final String subtitle;

  Option(this.text, this.subtitle);
}

enum QuestionType {
  multipleChoice,
  slider,
}
