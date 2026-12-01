/**
 * Monthly batch: calculates agent KPIs and stores them in Agent_Performance__c.
 * Run manually:  Database.executeBatch(new AgentPerformanceReport(), 50);
 * Custom period: Database.executeBatch(new AgentPerformanceReport(Date.newInstance(2026,10,1), Date.newInstance(2026,10,31)), 50);
 */
public without sharing class AgentPerformanceReport implements Database.Batchable<SObject>, Database.Stateful {

    private Date periodStart;
    private Date periodEnd;

    // Stateful counters, kept across batch chunks
    private Integer agentsProcessed = 0;
    private Integer recordsFailed   = 0;
    private List<String> errors     = new List<String>();

    // Default: previous calendar month
    public AgentPerformanceReport() {
        Date firstOfThisMonth = Date.today().toStartOfMonth();
        this.periodStart = firstOfThisMonth.addMonths(-1);
        this.periodEnd   = firstOfThisMonth.addDays(-1);
    }

    public AgentPerformanceReport(Date startDate, Date endDate) {
        this.periodStart = startDate;
        this.periodEnd   = endDate;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, User__c
            FROM Agent__c
            WHERE User__c != null
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Agent__c> scope) {
        Map<Id, Agent__c> agentByUser = new Map<Id, Agent__c>();
        for (Agent__c a : scope) {
            agentByUser.put(a.User__c, a);
        }
        Set<Id> userIds = agentByUser.keySet();

        // 1) Deals closed in the period, grouped by the property's agent
        Map<Id, AggregateResult> dealStats = new Map<Id, AggregateResult>();
        for (AggregateResult ar : [
            SELECT Property__r.Agent__c agentUser,
                   COUNT(Id) dealCount,
                   SUM(Sale_Price__c) revenue,
                   SUM(Commission__c) commission
            FROM Deal__c
            WHERE Close_Date__c >= :periodStart
              AND Close_Date__c <= :periodEnd
              AND Property__r.Agent__c IN :userIds
            GROUP BY Property__r.Agent__c
        ]) {
            dealStats.put((Id) ar.get('agentUser'), ar);
        }

        // 2) Visits in the period, grouped by the property's agent
        Map<Id, Integer> visitCounts = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Property__r.Agent__c agentUser, COUNT(Id) visitCount
            FROM Visit__c
            WHERE Visit_Date__c >= :periodStart
              AND Visit_Date__c <= :periodEnd
              AND Property__r.Agent__c IN :userIds
            GROUP BY Property__r.Agent__c
        ]) {
            visitCounts.put((Id) ar.get('agentUser'), (Integer) ar.get('visitCount'));
        }

        // 3) Build KPI records (one per agent per period)
        List<Agent_Performance__c> kpis = new List<Agent_Performance__c>();
        for (Id userId : userIds) {
            AggregateResult d = dealStats.get(userId);
            Integer deals   = d == null ? 0 : (Integer) d.get('dealCount');
            Decimal revenue = d == null || d.get('revenue') == null ? 0 : (Decimal) d.get('revenue');
            Decimal comm    = d == null || d.get('commission') == null ? 0 : (Decimal) d.get('commission');
            Integer visits  = visitCounts.containsKey(userId) ? visitCounts.get(userId) : 0;
            Decimal rate    = visits == 0 ? 0 : (Decimal.valueOf(deals) / visits * 100).setScale(2);

            Agent__c agent = agentByUser.get(userId);
            kpis.add(new Agent_Performance__c(
                Agent__c            = agent.Id,
                Period_Start__c     = periodStart,
                Period_End__c       = periodEnd,
                Properties_Sold__c  = deals,
                Revenue__c          = revenue,
                Total_Commission__c = comm,
                Total_Visits__c     = visits,
                Conversion_Rate__c  = rate,
                // External Id -> batch is safe to re-run for the same month
                Report_Key__c       = String.valueOf(agent.Id) + '_' + periodStart.year() + '_' + periodStart.month()
            ));
        }

        // 4) Upsert with partial success
        List<Database.UpsertResult> results =
            Database.upsert(kpis, Agent_Performance__c.Report_Key__c, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                agentsProcessed++;
            } else {
                recordsFailed++;
                errors.add(kpis[i].Report_Key__c + ': ' + results[i].getErrors()[0].getMessage());
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncApexJob job = [
            SELECT Status, NumberOfErrors, JobItemsProcessed, TotalJobItems
            FROM AsyncApexJob WHERE Id = :bc.getJobId()
        ];
        System.debug('AgentPerformanceReport finished. Status=' + job.Status
            + ', agents processed=' + agentsProcessed
            + ', failed=' + recordsFailed);
        if (!errors.isEmpty()) {
            System.debug(LoggingLevel.ERROR, String.join(errors, '\n'));
        }
    }
}