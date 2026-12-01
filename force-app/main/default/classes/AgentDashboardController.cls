public with sharing class AgentDashboardController {

    public class VisitOutcome {
        @AuraEnabled public String outcome;
        @AuraEnabled public Integer count;
    }

    public class Summary {
        @AuraEnabled public Integer dealCount = 0;
        @AuraEnabled public Decimal totalRevenue = 0;
        @AuraEnabled public Decimal totalCommission = 0;
        @AuraEnabled public Integer visitCount = 0;
        @AuraEnabled public List<VisitOutcome> visitsByOutcome = new List<VisitOutcome>();
        @AuraEnabled public List<Deal__c> recentDeals = new List<Deal__c>();
    }

    @AuraEnabled(cacheable=true)
    public static Summary getSummary() {
        Id userId = UserInfo.getUserId();
        Summary s = new Summary();

        AggregateResult dealAgg = [
            SELECT COUNT(Id) cnt, SUM(Sale_Price__c) revenue, SUM(Commission__c) commission
            FROM Deal__c
            WHERE OwnerId = :userId
            WITH USER_MODE
        ];
        s.dealCount = (Integer) dealAgg.get('cnt');
        s.totalRevenue = ((Decimal) dealAgg.get('revenue') ?? 0);
        s.totalCommission = ((Decimal) dealAgg.get('commission') ?? 0);

        for (AggregateResult ar : [
            SELECT Outcome__c outcome, COUNT(Id) cnt
            FROM Visit__c
            WHERE Property__r.Agent__c = :userId
            WITH USER_MODE
            GROUP BY Outcome__c
        ]) {
            VisitOutcome vo = new VisitOutcome();
            vo.outcome = (String) ar.get('outcome') ?? 'Not recorded';
            vo.count = (Integer) ar.get('cnt');
            s.visitsByOutcome.add(vo);
            s.visitCount += vo.count;
        }

        s.recentDeals = [
            SELECT Id, Name, Sale_Price__c, Commission__c, Close_Date__c, Property__r.Name
            FROM Deal__c
            WHERE OwnerId = :userId
            WITH USER_MODE
            ORDER BY Close_Date__c DESC NULLS LAST
            LIMIT 5
        ];
        return s;
    }
}