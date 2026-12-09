import unittest

from voice_control.intents import RuleResolver, normalise


class NormaliseTests(unittest.TestCase):
    def test_strips_spacing_and_punctuation(self):
        self.assertEqual(normalise(' 前 进！ '), '前进')


class ResolverTests(unittest.TestCase):
    def setUp(self):
        self.resolver = RuleResolver()

    def test_chinese_commands(self):
        self.assertEqual(self.resolver.resolve('前进').action, 'forward')
        self.assertEqual(self.resolver.resolve('向左转').action, 'left')
        self.assertEqual(self.resolver.resolve('停下').action, 'stop')

    def test_english_commands(self):
        self.assertEqual(self.resolver.resolve('go forward').action, 'forward')
        self.assertEqual(self.resolver.resolve('stop now').action, 'stop')

    def test_longest_phrase_wins(self):
        self.assertEqual(self.resolver.resolve('跟着我走').action, 'follow')

    def test_unknown_is_rejected(self):
        self.assertIsNone(self.resolver.resolve('今天天气不错'))
        self.assertIsNone(self.resolver.resolve(''))

    def test_stop_survives_noise(self):
        self.assertEqual(self.resolver.resolve('小车，停一下').action, 'stop')


if __name__ == '__main__':
    unittest.main()
