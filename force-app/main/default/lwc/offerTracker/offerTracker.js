import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getOffers from '@salesforce/apex/OfferController.getOffers';
import updateOfferStatus from '@salesforce/apex/OfferController.updateOfferStatus';

export default class OfferTracker extends LightningElement {
    @api recordId;

    offers = [];
    error;
    isSaving = false;
    wiredResult;

    @wire(getOffers, { propertyId: '$recordId' })
    wiredOffers(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.offers = data.map((o) => ({
                id: o.Id,
                name: o.Name,
                buyerName: o.Buyer__r ? o.Buyer__r.Name : 'Unknown buyer',
                amount: o.Offer_Amount__c,
                status: o.Status__c,
                expiryDate: o.Expiry_Date__c,
                isSubmitted: o.Status__c === 'Submitted'
            }));
            this.error = undefined;
        } else if (error) {
            this.offers = [];
            this.error = 'Could not load offers.';
        }
    }

    get hasOffers() {
        return this.offers.length > 0;
    }

    handleAccept(event) {
        this.changeStatus(event.target.dataset.id, 'Accepted');
    }

    handleReject(event) {
        this.changeStatus(event.target.dataset.id, 'Rejected');
    }

    async changeStatus(offerId, newStatus) {
        this.isSaving = true;
        try {
            await updateOfferStatus({ offerId, newStatus });
            this.dispatchEvent(
                new ShowToastEvent({
                    title: `Offer ${newStatus.toLowerCase()}`,
                    variant: 'success'
                })
            );
            await refreshApex(this.wiredResult);
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Could not update the offer',
                    message: error?.body?.message || 'Try again.',
                    variant: 'error'
                })
            );
        } finally {
            this.isSaving = false;
        }
    }
}