@IsTest
private class AgentPerformanceReportTest {

    private static final Date PERIOD_START = Date.newInstance(2026, 10, 1);
    private static final Date PERIOD_END   = Date.newInstance(2026, 10, 31);

    // Helper: agent + property
    private static Property__c setupProperty(User u, String tier) {
        TestDataFactory.createAgent(u, tier);
        return TestDataFactory.createProperty(); // Agent__c = current user
    }

    // Test 1: Agent with a deal and visits gets correct KPIs
    @IsTest
    static void testKpisCalculated() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        Property__c property = setupProperty(me, 'Senior');
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);

        Deal__c deal = new Deal__c(
            Name = 'Oct Deal', Property__c = property.Id, Offer__c = offer.Id,
            Sale_Price__c = 100000, Close_Date__c = Date.newInstance(2026, 10, 15)
        );
        insert deal;

        List<Visit__c> visits = new List<Visit__c>();
        for (Integer i = 0; i < 4; i++) {
            visits.add(new Visit__c(
                Property__c = property.Id, Buyer__c = buyer.Id,
                Visit_Date__c = Date.newInstance(2026, 10, 10)
            ));
        }
        insert visits;

        Test.startTest();
        Database.executeBatch(new AgentPerformanceReport(PERIOD_START, PERIOD_END), 200);
        Test.stopTest();

        List<Agent_Performance__c> kpis = [
            SELECT Properties_Sold__c, Revenue__c, Total_Visits__c, Conversion_Rate__c
            FROM Agent_Performance__c
        ];
        System.assertEquals(1, kpis.size(), 'One KPI record per agent.');
        System.assertEquals(1, kpis[0].Properties_Sold__c);
        System.assertEquals(100000, kpis[0].Revenue__c);
        System.assertEquals(4, kpis[0].Total_Visits__c);
        System.assertEquals(25.00, kpis[0].Conversion_Rate__c, '1 deal / 4 visits = 25%.');
    }

    // Test 2: Agent with no deals or visits gets zeros (no divide-by-zero)
    @IsTest
    static void testAgentWithNoActivity() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Junior');

        Test.startTest();
        Database.executeBatch(new AgentPerformanceReport(PERIOD_START, PERIOD_END), 200);
        Test.stopTest();

        Agent_Performance__c kpi = [
            SELECT Properties_Sold__c, Revenue__c, Total_Visits__c, Conversion_Rate__c
            FROM Agent_Performance__c LIMIT 1
        ];
        System.assertEquals(0, kpi.Properties_Sold__c);
        System.assertEquals(0, kpi.Revenue__c);
        System.assertEquals(0, kpi.Total_Visits__c);
        System.assertEquals(0, kpi.Conversion_Rate__c);
    }

    // Test 3: Re-running for the same period updates, not duplicates
    @IsTest
    static void testRerunDoesNotDuplicate() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');

        Test.startTest();
        Database.executeBatch(new AgentPerformanceReport(PERIOD_START, PERIOD_END), 200);
        Database.executeBatch(new AgentPerformanceReport(PERIOD_START, PERIOD_END), 200);
        Test.stopTest();

        System.assertEquals(1, [SELECT COUNT() FROM Agent_Performance__c], 'Upsert should not duplicate.');
    }

    // Test 4: Default constructor uses the previous calendar month
    @IsTest
    static void testDefaultConstructor() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');

        Test.startTest();
        Database.executeBatch(new AgentPerformanceReport(), 200);
        Test.stopTest();

        Date expectedStart = Date.today().toStartOfMonth().addMonths(-1);
        Agent_Performance__c kpi = [SELECT Period_Start__c, Period_End__c FROM Agent_Performance__c LIMIT 1];
        System.assertEquals(expectedStart, kpi.Period_Start__c);
        System.assertEquals(Date.today().toStartOfMonth().addDays(-1), kpi.Period_End__c);
    }

    // Test 5: Scheduler queues the batch
    @IsTest
    static void testScheduler() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');

        Test.startTest();
        String jobId = System.schedule(
            'APR Scheduler Test',
            '0 0 2 1 * ?',
            new AgentPerformanceReportScheduler()
        );
        Test.stopTest();

        CronTrigger ct = [
            SELECT CronExpression, TimesTriggered
            FROM CronTrigger WHERE Id = :jobId
        ];
        System.assertEquals('0 0 2 1 * ?', ct.CronExpression);
        System.assertEquals(0, ct.TimesTriggered, 'Job should be scheduled but not yet fired.');

        // Call execute directly so both scheduler lines are covered
        new AgentPerformanceReportScheduler().execute(null);
    }
}