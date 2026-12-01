@IsTest
private class AgentDashboardControllerTest {

    @IsTest
    static void testEmptyDashboard() {
        AgentDashboardController.Summary s = AgentDashboardController.getSummary();

        System.assertEquals(0, s.dealCount);
        System.assertEquals(0, s.totalRevenue);
        System.assertEquals(0, s.totalCommission);
        System.assertEquals(0, s.visitCount);
        System.assert(s.visitsByOutcome.isEmpty());
        System.assert(s.recentDeals.isEmpty());
    }

    @IsTest
    static void testDashboardWithDealsAndVisits() {
        Property__c p = TestDataFactory.createProperty();
        p.Price__c = 3500000;
        p.Agent__c = UserInfo.getUserId();
        update p;

        Buyer__c b = new Buyer__c(Name = 'Asha Rao', Email__c = 'asha@example.com');
        insert b;

        insert new Deal__c(
            Name = 'Test Deal',
            Property__c = p.Id,
            Sale_Price__c = 3400000,
            Close_Date__c = Date.today()
        );

        insert new List<Visit__c>{
            new Visit__c(Property__c = p.Id, Buyer__c = b.Id, Visit_Date__c = Date.today().addDays(1), Outcome__c = 'Interested'),
            new Visit__c(Property__c = p.Id, Buyer__c = b.Id, Visit_Date__c = Date.today().addDays(2))
        };

        AgentDashboardController.Summary s = AgentDashboardController.getSummary();

        System.assertEquals(1, s.dealCount);
        System.assertEquals(3400000, s.totalRevenue);
        System.assertNotEquals(null, s.totalCommission);
        System.assertEquals(1, s.recentDeals.size());
        System.assertEquals(2, s.visitCount);
        System.assertEquals(2, s.visitsByOutcome.size());

        Set<String> outcomes = new Set<String>();
        for (AgentDashboardController.VisitOutcome vo : s.visitsByOutcome) {
            outcomes.add(vo.outcome);
        }
        System.assert(outcomes.contains('Interested'));
        System.assert(outcomes.contains('Not recorded'), 'A blank outcome is labelled Not recorded.');
    }
}