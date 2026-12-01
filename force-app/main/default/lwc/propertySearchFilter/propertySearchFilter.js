import { LightningElement } from 'lwc';

export default class PropertySearchFilter extends LightningElement {
    territory = '';
    propertyType = '';
    minPrice = '';
    maxPrice = '';

    territoryOptions = [
        { label: 'All', value: '' },
        { label: 'viman nagar', value: 'viman nagar' },
        { label: 'kothrud', value: 'kothrud' },
        { label: 'wakad', value: 'wakad' }
    ];

    typeOptions = [
        { label: 'All', value: '' },
        { label: 'Apartment', value: 'Apartment' },
        { label: 'Villa', value: 'Villa' },
        { label: 'Plot', value: 'Plot' },
        { label: 'Commercial', value: 'Commercial' }
    ];

    handleChange(event) {
        const field = event.target.name;
        this[field] = event.target.value;

        this.dispatchEvent(
            new CustomEvent('filterchanged', {
                detail: {
                    territory: this.territory,
                    propertyType: this.propertyType,
                    minPrice: this.minPrice,
                    maxPrice: this.maxPrice
                }
            })
        );
    }
}