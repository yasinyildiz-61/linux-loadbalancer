#!/usr/bin/env python3
"""
Flask API Server for Load Balancer Testing
This is a simple API server that responds to various endpoints for testing load balancing.
"""

from flask import Flask, jsonify, request
import socket
import os
import time
import random

app = Flask(__name__)

# Get server information
HOSTNAME = socket.gethostname()
IP_ADDRESS = socket.gethostbyname(HOSTNAME)
SERVER_ID = os.environ.get('SERVER_ID', 'api1')

@app.route('/')
def index():
    """Root endpoint"""
    return jsonify({
        'message': 'API Server is running',
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'ip': IP_ADDRESS,
        'timestamp': time.time()
    })

@app.route('/health')
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'timestamp': time.time()
    })

@app.route('/api/health')
def api_health():
    """API health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'timestamp': time.time()
    })

@app.route('/api/test')
def api_test():
    """API test endpoint"""
    return jsonify({
        'message': 'API test successful',
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'ip': IP_ADDRESS,
        'timestamp': time.time(),
        'request_id': random.randint(1000, 9999)
    })

@app.route('/api/users')
def get_users():
    """Get users endpoint"""
    users = [
        {'id': 1, 'name': 'John Doe', 'email': 'john@example.com'},
        {'id': 2, 'name': 'Jane Smith', 'email': 'jane@example.com'},
        {'id': 3, 'name': 'Bob Johnson', 'email': 'bob@example.com'}
    ]
    return jsonify({
        'users': users,
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'count': len(users)
    })

@app.route('/api/users/<int:user_id>')
def get_user(user_id):
    """Get specific user endpoint"""
    users = {
        1: {'id': 1, 'name': 'John Doe', 'email': 'john@example.com'},
        2: {'id': 2, 'name': 'Jane Smith', 'email': 'jane@example.com'},
        3: {'id': 3, 'name': 'Bob Johnson', 'email': 'bob@example.com'}
    }
    
    if user_id in users:
        return jsonify({
            'user': users[user_id],
            'server': SERVER_ID,
            'hostname': HOSTNAME
        })
    else:
        return jsonify({'error': 'User not found'}), 404

@app.route('/api/status')
def status():
    """Server status endpoint"""
    return jsonify({
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'ip': IP_ADDRESS,
        'uptime': time.time(),
        'requests_handled': random.randint(100, 1000),
        'memory_usage': random.uniform(10.0, 50.0),
        'cpu_usage': random.uniform(5.0, 30.0)
    })

@app.route('/api/echo', methods=['POST'])
def echo():
    """Echo endpoint that returns the request data"""
    data = request.get_json() or {}
    return jsonify({
        'echo': data,
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'timestamp': time.time()
    })

@app.route('/api/slow')
def slow_endpoint():
    """Slow endpoint for testing timeouts"""
    time.sleep(random.uniform(1, 3))
    return jsonify({
        'message': 'Slow response completed',
        'server': SERVER_ID,
        'hostname': HOSTNAME,
        'duration': random.uniform(1, 3)
    })

@app.route('/api/error')
def error_endpoint():
    """Error endpoint for testing error handling"""
    return jsonify({
        'error': 'Simulated error',
        'server': SERVER_ID,
        'hostname': HOSTNAME
    }), 500

@app.errorhandler(404)
def not_found(error):
    """404 error handler"""
    return jsonify({
        'error': 'Endpoint not found',
        'server': SERVER_ID,
        'hostname': HOSTNAME
    }), 404

@app.errorhandler(500)
def internal_error(error):
    """500 error handler"""
    return jsonify({
        'error': 'Internal server error',
        'server': SERVER_ID,
        'hostname': HOSTNAME
    }), 500

if __name__ == '__main__':
    print(f"Starting API server {SERVER_ID} on {HOSTNAME} ({IP_ADDRESS})")
    app.run(host='0.0.0.0', port=8080, debug=False) 