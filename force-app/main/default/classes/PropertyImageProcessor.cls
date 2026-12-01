/**
 * Queueable: validates Property image URLs in the background and
 * stores the result in Property__c.Image_Status__c (Valid / Invalid).
 *
 * Run: System.enqueueJob(new PropertyImageProcessor(propertyIds));
 */
public with sharing class PropertyImageProcessor implements Queueable {

    private static final Set<String> ALLOWED_EXTENSIONS =
        new Set<String>{ '.jpg', '.jpeg', '.png', '.gif', '.webp' };

    private Set<Id> propertyIds;

    public PropertyImageProcessor(Set<Id> propertyIds) {
        this.propertyIds = propertyIds;
    }

    public void execute(QueueableContext context) {
        List<Property__c> properties = [
            SELECT Id, Image_URL__c, Image_Status__c
            FROM Property__c
            WHERE Id IN :propertyIds
        ];

        List<Property__c> toUpdate = new List<Property__c>();
        for (Property__c p : properties) {
            String newStatus = isValidImageUrl(p.Image_URL__c) ? 'Valid' : 'Invalid';
            if (p.Image_Status__c != newStatus) {
                toUpdate.add(new Property__c(Id = p.Id, Image_Status__c = newStatus));
            }
        }

        if (!toUpdate.isEmpty()) {
            List<Database.SaveResult> results = Database.update(toUpdate, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    System.debug(LoggingLevel.ERROR, 'Image status update failed for '
                        + toUpdate[i].Id + ': ' + results[i].getErrors()[0].getMessage());
                }
            }
        }
    }

    // A URL is valid if it is https and points to an image file type
    @TestVisible
    private static Boolean isValidImageUrl(String url) {
        if (String.isBlank(url)) {
            return false;
        }
        String cleaned = url.trim().toLowerCase();
        if (!cleaned.startsWith('https://')) {
            return false;
        }
        String path = cleaned.substringBefore('?').substringBefore('#');
        for (String ext : ALLOWED_EXTENSIONS) {
            if (path.endsWith(ext)) {
                return true;
            }
        }
        return false;
    }
}