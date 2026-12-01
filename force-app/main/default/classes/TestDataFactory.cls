@IsTest
public class TestDataFactory {

    public static Buyer__c createBuyer() {
        Buyer__c buyer = new Buyer__c(
            Name = 'Test Buyer',
            Email__c = 'buyer@test.com',
            Budget__c = 500000,
            Preferred_Area__c = 'Pune'
        );
        insert buyer;
        return buyer;
    }

    // Buyer with a blank email, for testing the "no recipient" path
    public static Buyer__c createBuyerWithoutEmail() {
        Buyer__c buyer = new Buyer__c(
            Name = 'Test Buyer Without Email',
            Email__c = null,
            Budget__c = 500000,
            Preferred_Area__c = 'Pune'
        );
        insert buyer;
        return buyer;
    }

    public static Property__c createProperty() {
        Property__c property = new Property__c(
            Name = 'Test Property',
            Price__c = 100000,
            Area__c = 1200,
            Estimated_Value__c = 95000,
            Type__c = 'Apartment',
            Status__c = 'Available',
            Territory__c = 'kothrud',
            Agent__c = UserInfo.getUserId()
        );
        insert property;
        return property;
    }

    public static Agent__c createAgent(User agentUser, String tier) {
        Agent__c agent = new Agent__c(
            Name = 'Test Agent',
            User__c = agentUser.Id,
            Tier__c = tier,
            Territory__c = 'kothrud',
            Commission_Rate__c = 2
        );
        insert agent;
        return agent;
    }

    public static Offer__c createOffer(
        Id propertyId,
        Id buyerId,
        Decimal amount
    ) {
        Offer__c offer = new Offer__c(
            Property__c = propertyId,
            Buyer__c = buyerId,
            Offer_Amount__c = amount,
            Expiry_Date__c = Date.today().addDays(30),
            Status__c = 'Submitted'
        );
        insert offer;
        return offer;
    }

    public static Deal__c createDeal(
        Id propertyId,
        Id offerId,
        Decimal salePrice
    ) {
        Deal__c deal = new Deal__c(
            Name = 'Test Deal',
            Property__c = propertyId,
            Offer__c = offerId,
            Sale_Price__c = salePrice,
            Close_Date__c = Date.today()
        );
        insert deal;
        return deal;
    }
}