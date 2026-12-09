import unittest

from voice_control.safety import SafetyGate, SafetyPolicy, wheel_speeds


class SpeedTests(unittest.TestCase):
    def test_clamps_both_directions(self):
        gate = SafetyGate(SafetyPolicy(max_speed=0.35))
        self.assertEqual(gate.clamp_speed(0.9), 0.35)
        self.assertEqual(gate.clamp_speed(-0.9), -0.35)

    def test_pulse_cap(self):
        gate = SafetyGate(SafetyPolicy(max_pulse_seconds=2.0))
        self.assertEqual(gate.clamp_pulse(30), 2.0)
        self.assertEqual(gate.clamp_pulse(-1), 0.0)


class RateLimitTests(unittest.TestCase):
    def test_second_command_is_dropped_within_gap(self):
        now = [0.0]
        gate = SafetyGate(SafetyPolicy(min_gap_seconds=0.3), clock=lambda: now[0])
        self.assertTrue(gate.allow('forward'))
        self.assertFalse(gate.allow('forward'))
        now[0] = 0.5
        self.assertTrue(gate.allow('forward'))

    def test_stop_bypasses_gap(self):
        now = [0.0]
        gate = SafetyGate(SafetyPolicy(min_gap_seconds=5), clock=lambda: now[0])
        self.assertTrue(gate.allow('forward'))
        self.assertTrue(gate.allow('stop'))

    def test_watchdog(self):
        now = [0.0]
        gate = SafetyGate(SafetyPolicy(watchdog_seconds=3), clock=lambda: now[0])
        gate.allow('forward')
        now[0] = 3.1
        self.assertTrue(gate.watchdog_expired())


class WheelTests(unittest.TestCase):
    def test_directions(self):
        self.assertEqual(wheel_speeds('forward', 0.3), (0.3, 0.3))
        self.assertEqual(wheel_speeds('backward', 0.3), (-0.3, -0.3))
        self.assertEqual(wheel_speeds('left', 0.3), (-0.3, 0.3))
        self.assertEqual(wheel_speeds('right', 0.3), (0.3, -0.3))
        self.assertEqual(wheel_speeds('stop', 0.3), (0.0, 0.0))


if __name__ == '__main__':
    unittest.main()
