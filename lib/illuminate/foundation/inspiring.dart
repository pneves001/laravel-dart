part of 'foundation.dart';

/// Inspiring quotes (`Illuminate\Foundation\Inspiring`).
class Inspiring {
  static const List<String> quotes = [
    'Act only according to that maxim whereby you can, at the same time, will that it should become a universal law. - Immanuel Kant',
    'An unexamined life is not worth living. - Socrates',
    'Be present above all else. - Naval Ravikant',
    'Do what you can, with what you have, where you are. - Theodore Roosevelt',
    'Happiness is not something readymade. It comes from your own actions. - Dalai Lama',
    'He who is contented is rich. - Laozi',
    'I begin to speak only when I am certain what I will say is not better left unsaid. - Cato the Younger',
    'It is quality rather than quantity that matters. - Lucius Annaeus Seneca',
    'Knowing is not enough; we must apply. Being willing is not enough; we must do. - Leonardo da Vinci',
    'Let all your things have their places; let each part of your business have its time. - Benjamin Franklin',
    'No surplus words or unnecessary actions. - Marcus Aurelius',
    'Nothing worth having comes easy. - Theodore Roosevelt',
    'Order your soul. Reduce your wants. - Augustine',
    'Simplicity is an acquired taste. - Katharine Gerould',
    'Simplicity is the consequence of refined emotions. - Jean D\'Alembert',
    'Simplicity is the ultimate sophistication. - Leonardo da Vinci',
    'Simplicity is about subtracting the obvious and adding the meaningful. - John Maeda',
    'Smile, breathe, and go slowly. - Thich Nhat Hanh',
    'The best way to predict the future is to invent it. - Alan Kay',
    'The only way to do great work is to love what you do. - Steve Jobs',
    'Very little is needed to make a happy life. - Marcus Aurelius',
    'Waste no more time arguing what a good man should be, be one. - Marcus Aurelius',
    'Well begun is half done. - Aristotle',
    'When there is no desire, all things are at peace. - Laozi',
  ];

  static String quote([Random? rng]) {
    final r = rng ?? Random();
    return quotes[r.nextInt(quotes.length)];
  }
}
