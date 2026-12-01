import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import bookVisit from '@salesforce/apex/PropertyController.bookVisit';

const STATUS_CLASS = {
    available: 'badge badge-available',
    'under offer': 'badge badge-offer',
    sold: 'badge badge-sold'
};

export default class PropertyCard extends NavigationMixin(LightningElement) {
    @api property;

    showModal = false;
    isSaving = false;
    errorMessage;
    buyerName = '';
    buyerEmail = '';
    visitDate = '';

    get statusClass() {
        const key = (this.property?.Status__c || '').toLowerCase();
        return STATUS_CLASS[key] || 'badge';
    }

    get isSold() {
        return this.property?.Status__c === 'Sold';
    }

    get metaLine() {
        const parts = [this.property?.Type__c, this.property?.Territory__c];
        if (this.property?.Area__c) {
            parts.push(`${this.property.Area__c} sq ft`);
        }
        return parts.filter(Boolean).join(', ');
    }

    handleView(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.property.Id,
                objectApiName: 'Property__c',
                actionName: 'view'
            }
        });
    }

    openModal() {
        this.errorMessage = undefined;
        this.showModal = true;
    }

    closeModal() {
        this.showModal = false;
    }

    handleInput(event) {
        this[event.target.name] = event.target.value;
    }

    async handleSubmit() {
        const inputs = [...this.template.querySelectorAll('lightning-input')];
        const allValid = inputs.reduce((ok, i) => i.reportValidity() && ok, true);
        if (!allValid) {
            return;
        }

        this.isSaving = true;
        this.errorMessage = undefined;
        try {
            await bookVisit({
                propertyId: this.property.Id,
                buyerName: this.buyerName,
                buyerEmail: this.buyerEmail,
                visitDate: this.visitDate
            });
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Visit requested',
                    message: `Your visit to ${this.property.Name} is booked.`,
                    variant: 'success'
                })
            );
            this.showModal = false;
            this.visitDate = '';
        } catch (error) {
            this.errorMessage = error?.body?.message || 'The visit could not be booked. Try again.';
        } finally {
            this.isSaving = false;
        }
    }
}