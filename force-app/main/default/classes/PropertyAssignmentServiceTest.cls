@IsTest
private class PropertyAssignmentServiceTest {

    private static User createUser(String suffix) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            FirstName = 'Agent', LastName = 'Test' + suffix,
            Alias = 'ag' + suffix, Email = 'agent' + suffix + '@test.com',
            Username = 'agent' + suffix + System.currentTimeMillis() + '@test.com',
            ProfileId = p.Id, TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_IN', EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;
        return u;
    }

    private static Agent__c createAgentIn(User u, String territory) {
        Agent__c a = new Agent__c(
            Name = 'Agent ' + u.Alias, User__c = u.Id, Tier__c = 'Junior',
            Territory__c = territory, Commission_Rate__c = 1
        );
        insert a;
        return a;
    }

    private static Buyer__c newBuyer(String area) {
        return new Buyer__c(
            Name = 'Buyer ' + area, Email__c = 'b@test.com',
            Budget__c = 500000, Preferred_Area__c = area
        );
    }

    // Test 1: Buyer is assigned to the agent covering the area
    @IsTest
    static void testAssignsByTerritory() {
        User u1 = createUser('1');
        User u2 = createUser('2');
        createAgentIn(u1, 'Kothrud');
        createAgentIn(u2, 'Baner');

        Buyer__c b = newBuyer('Baner');
        Test.startTest();
        insert b;
        Test.stopTest();

        System.assertEquals(u2.Id,
            [SELECT Assigned_Agent__c FROM Buyer__c WHERE Id = :b.Id].Assigned_Agent__c);
    }

    // Test 2: Load balancing spreads buyers evenly
    @IsTest
    static void testLoadBalancing() {
        User u1 = createUser('1');
        User u2 = createUser('2');
        createAgentIn(u1, 'Kothrud');
        createAgentIn(u2, 'Kothrud');

        List<Buyer__c> buyers = new List<Buyer__c>();
        for (Integer i = 0; i < 4; i++) {
            buyers.add(newBuyer('Kothrud'));
        }
        Test.startTest();
        insert buyers;
        Test.stopTest();

        System.assertEquals(2, [SELECT COUNT() FROM Buyer__c WHERE Assigned_Agent__c = :u1.Id]);
        System.assertEquals(2, [SELECT COUNT() FROM Buyer__c WHERE Assigned_Agent__c = :u2.Id]);
    }

    // Test 3: Existing workload is respected
    @IsTest
    static void testExistingWorkloadRespected() {
        User u1 = createUser('1');
        User u2 = createUser('2');
        createAgentIn(u1, 'Kothrud');
        createAgentIn(u2, 'Kothrud');

        Buyer__c busy = newBuyer('Kothrud');
        busy.Assigned_Agent__c = u1.Id;
        insert busy;

        Buyer__c next = newBuyer('Kothrud');
        insert next;

        System.assertEquals(u2.Id,
            [SELECT Assigned_Agent__c FROM Buyer__c WHERE Id = :next.Id].Assigned_Agent__c,
            'u2 has less work, so should get the buyer.');
    }

    // Test 4: No agent in the area leaves the buyer unassigned
    @IsTest
    static void testNoAgentInArea() {
        createAgentIn(createUser('1'), 'Kothrud');

        Buyer__c b = newBuyer('Hinjewadi');
        insert b;

        System.assertEquals(null,
            [SELECT Assigned_Agent__c FROM Buyer__c WHERE Id = :b.Id].Assigned_Agent__c);
    }

    // Test 5: Already-assigned buyer is not reassigned
    @IsTest
    static void testExistingAssignmentKept() {
        User u1 = createUser('1');
        User u2 = createUser('2');
        createAgentIn(u1, 'Kothrud');
        createAgentIn(u2, 'Kothrud');

        Buyer__c b = newBuyer('Kothrud');
        b.Assigned_Agent__c = u2.Id;
        insert b;

        System.assertEquals(u2.Id,
            [SELECT Assigned_Agent__c FROM Buyer__c WHERE Id = :b.Id].Assigned_Agent__c);
    }

    // Test 6: Edge cases: null/empty lists, no agents, blank area
    @IsTest
    static void testEdgeCases() {
        PropertyAssignmentService.assignAgents(null);
        PropertyAssignmentService.assignAgents(new List<Buyer__c>());

        Buyer__c noAgents = newBuyer('Kothrud');
        PropertyAssignmentService.assignAgents(new List<Buyer__c>{ noAgents });
        System.assertEquals(null, noAgents.Assigned_Agent__c);

        createAgentIn(createUser('1'), 'Kothrud');
        Buyer__c blank = newBuyer(null);
        PropertyAssignmentService.assignAgents(new List<Buyer__c>{ blank });
        System.assertEquals(null, blank.Assigned_Agent__c);
    }

    // Test 7: Bulk, 200 buyers
    @IsTest
    static void testBulk200Buyers() {
        createAgentIn(createUser('1'), 'Kothrud');
        createAgentIn(createUser('2'), 'Kothrud');

        List<Buyer__c> buyers = new List<Buyer__c>();
        for (Integer i = 0; i < 200; i++) {
            buyers.add(newBuyer('Kothrud'));
        }
        Test.startTest();
        insert buyers;
        Test.stopTest();

        System.assertEquals(200, [SELECT COUNT() FROM Buyer__c WHERE Assigned_Agent__c != null]);
    }
}