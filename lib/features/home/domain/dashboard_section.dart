/// Customizable dashboard sections, in default display order.
enum DashboardSection {
  overview("Today's overview", 'Productivity score and daily goals'),
  priorities("Today's priorities", 'Your most important tasks'),
  focus('Focus summary', 'Focus time against your goal'),
  health('Health summary', 'Water intake and workouts'),
  finance('Financial summary', "Today's and this month's spending"),
  habits('Habit progress', "Today's habits at a glance"),
  reminders('Upcoming reminders', 'Medicine, events and task reminders'),
  weekly('Weekly progress', 'Productivity score over the last 7 days');

  const DashboardSection(this.label, this.description);

  final String label;
  final String description;

  static const defaultOrder = <DashboardSection>[
    overview,
    priorities,
    focus,
    health,
    finance,
    habits,
    reminders,
    weekly,
  ];

  static DashboardSection? tryParse(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}
