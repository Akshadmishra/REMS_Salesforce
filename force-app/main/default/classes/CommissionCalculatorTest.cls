@IsTest
private class CommissionCalculatorTest {

    @IsTest
    static void testGetRate() {
        System.assertEquals(Decimal.valueOf('0.01'),  CommissionCalculator.getRate('Junior'));
        System.assertEquals(Decimal.valueOf('0.015'), CommissionCalculator.getRate('Senior'));
        System.assertEquals(Decimal.valueOf('0.02'),  CommissionCalculator.getRate('Top'));
        System.assertEquals(Decimal.valueOf('0'),     CommissionCalculator.getRate(''));
        System.assertEquals(Decimal.valueOf('0'),     CommissionCalculator.getRate('Invalid'));
    }

    @IsTest
    static void testCalculate() {
        System.assertEquals(Decimal.valueOf('100.00'), CommissionCalculator.calculate(10000, 'Junior'));
        System.assertEquals(Decimal.valueOf('150.00'), CommissionCalculator.calculate(10000, 'Senior'));
        System.assertEquals(Decimal.valueOf('200.00'), CommissionCalculator.calculate(10000, 'Top'));
        System.assertEquals(Decimal.valueOf('0'),      CommissionCalculator.calculate(null, 'Junior'));
        System.assertEquals(Decimal.valueOf('0'),      CommissionCalculator.calculate(0, 'Junior'));
        System.assertEquals(Decimal.valueOf('0'),      CommissionCalculator.calculate(-1000, 'Junior'));
    }

    @IsTest
    static void testRounding() {
        System.assertEquals(
            Decimal.valueOf('123.46'),
            CommissionCalculator.calculate(12345.67, 'Junior')
        );
    }

    @IsTest
    static void testApplyToDeals() {
        User agentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(agentUser, 'Junior');

        Property__c property = TestDataFactory.createProperty();
        property.Agent__c = agentUser.Id;
        update property;

        Deal__c deal = new Deal__c(
            Name = 'Test Commission Deal',
            Property__c = property.Id,
            Sale_Price__c = 10000,
            Close_Date__c = Date.today()
        );

        Test.startTest();
        CommissionCalculator.applyToDeals(new List<Deal__c>{ deal });
        Test.stopTest();

        System.assertEquals(Decimal.valueOf('100.00'), deal.Commission__c);
    }

    @IsTest
    static void testEmptyAndNullLists() {
        CommissionCalculator.applyToDeals(null);
        CommissionCalculator.applyToDeals(new List<Deal__c>());

        System.assertEquals(Decimal.valueOf('0'), CommissionCalculator.calculate(10000, 'Invalid'));
    }

    @IsTest
    static void testCommissionCapApplied() {
        // Top tier: 10,000,000 x 2% = 200,000, which exceeds the cap
        System.assertEquals(
            CommissionCalculator.MAX_COMMISSION,
            CommissionCalculator.calculate(10000000, 'Top'),
            'Commission above the cap should be limited to the cap.'
        );
    }

    @IsTest
    static void testCommissionExactlyAtCap() {
        // Top tier: 2,500,000 x 2% = 50,000, exactly the cap
        System.assertEquals(
            CommissionCalculator.MAX_COMMISSION,
            CommissionCalculator.calculate(2500000, 'Top')
        );
    }

    @IsTest
    static void testCommissionJustBelowCapNotCapped() {
        // Senior tier: 3,000,000 x 1.5% = 45,000, below the cap
        System.assertEquals(
            Decimal.valueOf('45000.00'),
            CommissionCalculator.calculate(3000000, 'Senior')
        );
    }

    @IsTest
    static void testTierIsCaseInsensitiveAndTrimmed() {
        System.assertEquals(Decimal.valueOf('0.01'),  CommissionCalculator.getRate('JUNIOR'));
        System.assertEquals(Decimal.valueOf('0.015'), CommissionCalculator.getRate('  senior '));
    }

    @IsTest
    static void testApplyToDealsWithoutAgentGivesZero() {
        // The property's agent has no Agent__c record, so there is no tier and commission is 0
        Property__c property = TestDataFactory.createProperty();
        Deal__c deal = new Deal__c(
            Name = 'No Agent Deal',
            Property__c = property.Id,
            Sale_Price__c = 10000,
            Close_Date__c = Date.today()
        );

        CommissionCalculator.applyToDeals(new List<Deal__c>{ deal });

        System.assertEquals(0, deal.Commission__c);
    }
}