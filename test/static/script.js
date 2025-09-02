// Sample JavaScript file for load balancer testing

console.log('Static JavaScript file loaded successfully!');

// Function to update timestamp
function updateTimestamp() {
    const timestampElement = document.getElementById('timestamp');
    if (timestampElement) {
        timestampElement.textContent = new Date().toLocaleString();
    }
}

// Function to add dynamic content
function addDynamicContent() {
    const container = document.querySelector('.container');
    if (container) {
        const dynamicSection = document.createElement('div');
        dynamicSection.className = 'content-section';
        dynamicSection.innerHTML = `
            <h3>Dynamic Content</h3>
            <p>This content was added dynamically via JavaScript.</p>
            <p>Server: Static Content Server</p>
            <p>Load Balancer Test: PASSED</p>
        `;
        container.appendChild(dynamicSection);
    }
}

// Function to test AJAX requests
function testAjaxRequest() {
    fetch('/api/test')
        .then(response => response.json())
        .then(data => {
            console.log('AJAX test successful:', data);
        })
        .catch(error => {
            console.error('AJAX test failed:', error);
        });
}

// Initialize when DOM is loaded
document.addEventListener('DOMContentLoaded', function() {
    console.log('DOM loaded, initializing...');
    
    // Update timestamp
    updateTimestamp();
    
    // Add dynamic content
    addDynamicContent();
    
    // Test AJAX request
    testAjaxRequest();
    
    // Update timestamp every second
    setInterval(updateTimestamp, 1000);
    
    console.log('Initialization complete!');
});

// Export functions for testing
if (typeof module !== 'undefined' && module.exports) {
    module.exports = {
        updateTimestamp,
        addDynamicContent,
        testAjaxRequest
    };
} 