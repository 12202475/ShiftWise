class PlannerSettings {
  const PlannerSettings({
    this.hourlyRate = 25,
    this.assignmentReminders = true,
    this.shiftReminders = true,
    this.darkMode = false,
  });

  final double hourlyRate;
  final bool assignmentReminders;
  final bool shiftReminders;
  final bool darkMode;

  PlannerSettings withHourlyRate(double rate) => PlannerSettings(
    hourlyRate: rate,
    assignmentReminders: assignmentReminders,
    shiftReminders: shiftReminders,
    darkMode: darkMode,
  );
}
