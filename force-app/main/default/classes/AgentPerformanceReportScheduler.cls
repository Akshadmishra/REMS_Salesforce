/**
 * Schedules the monthly KPI batch: 2:00 AM on the 1st of every month.
 * Run once in Anonymous Apex:
 *   System.schedule('Monthly Agent Performance Report', '0 0 2 1 * ?', new AgentPerformanceReportScheduler());
 */
public class AgentPerformanceReportScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new AgentPerformanceReport(), 50);
    }
}