import 'package:diabetica/models/question_model.dart';

final List<Question> questions = [
  Question(
    id: 0,
    question: 'Are you experiencing frequent urination?',
    description:
        'Frequent urination is one of the most common early signs of diabetes.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, very frequently', 'More than 8 times per day'),
      Option('Occasionally', 'A few times more than usual'),
      Option('No, not at all', 'Normal frequency'),
    ],
  ),
  Question(
    id: 1,
    question: 'Have you noticed unexplained weight loss?',
    description:
        'Sudden weight loss without trying can indicate high blood sugar.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, significant loss', 'More than 5-10 lbs recently'),
      Option('Some weight loss', 'A few pounds'),
      Option('No weight loss', 'Weight is stable'),
    ],
  ),
  Question(
    id: 2,
    question: 'Are you experiencing increased hunger?',
    description: 'Constant hunger despite eating can be a diabetes symptom.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, constantly hungry', 'Even after eating meals'),
      Option('Sometimes', 'Occasional increased appetite'),
      Option('No, appetite is normal', 'Normal hunger levels'),
    ],
  ),
  Question(
    id: 3,
    question: 'Are you experiencing excessive thirst or a dry mouth?',
    description:
        'Polydipsia (excessive thirst) is a common early indicator of elevated glucose levels.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, frequently', 'Constant need to drink water, even at night'),
      Option('Occasionally', 'More than usual, but manageable'),
      Option('No, not at all', 'Thirst levels feel normal'),
    ],
  ),
  Question(
    id: 4,
    question: 'Rate the severity of your blurred vision:',
    description:
        'High blood sugar levels can cause the lens of your eye to swell, leading to temporary vision changes.',
    type: QuestionType.slider,
    sliderMin: 0,
    sliderMax: 3,
    sliderLabels: ['None', 'Mild', 'Moderate', 'Severe'],
  ),
  Question(
    id: 5,
    question: 'Are you experiencing fatigue or tiredness?',
    description:
        'When cells don\'t get enough glucose, you may feel tired and weak.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, extreme fatigue', 'Exhausted even after rest'),
      Option('Moderate tiredness', 'More tired than usual'),
      Option('No unusual fatigue', 'Normal energy levels'),
    ],
  ),
  Question(
    id: 6,
    question: 'Have you noticed slow-healing wounds or frequent infections?',
    description:
        'High glucose levels can affect circulation and wound healing.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, multiple issues', 'Wounds heal very slowly'),
      Option('Occasionally', 'Some delayed healing'),
      Option('No issues', 'Normal healing'),
    ],
  ),
  Question(
    id: 7,
    question: 'Are you experiencing tingling or numbness in hands or feet?',
    description:
        'Nerve damage (neuropathy) can occur with prolonged high blood sugar.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, frequently', 'Regular tingling or numbness'),
      Option('Sometimes', 'Occasional sensations'),
      Option('No', 'No nerve-related symptoms'),
    ],
  ),
  Question(
    id: 8,
    question: 'Do you have a family history of diabetes?',
    description:
        'Family history is a significant risk factor for developing diabetes.',
    type: QuestionType.multipleChoice,
    options: [
      Option('Yes, immediate family', 'Parent or sibling with diabetes'),
      Option('Yes, extended family', 'Grandparent, aunt, or uncle'),
      Option('No family history', 'No known diabetes in family'),
    ],
  ),
  Question(
    id: 9,
    question: 'How would you rate your overall stress levels?',
    description:
        'Chronic stress can affect blood sugar levels and diabetes risk.',
    type: QuestionType.slider,
    sliderMin: 0,
    sliderMax: 3,
    sliderLabels: ['Low', 'Moderate', 'High', 'Very High'],
  ),
];
