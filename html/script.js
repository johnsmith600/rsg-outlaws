// Global variables
let currentData = {
    player: { reputation: { reputation: 0, level: 'Unknown' }, bounty: 0 },
    outlaws: [],
    gangs: [],
    lootDrops: {},
    bounties: {}
};

let activityLog = [];

// Utility functions
function formatDistance(distance) {
    return distance < 1000 ? `${Math.round(distance)}m` : `${(distance / 1000).toFixed(1)}km`;
}

function formatTime(timestamp) {
    const now = Date.now();
    const diff = now - timestamp;
    const minutes = Math.floor(diff / 60000);
    const hours = Math.floor(minutes / 60);
    
    if (hours > 0) return `${hours}h ago`;
    if (minutes > 0) return `${minutes}m ago`;
    return 'Just now';
}

function addActivity(message, type = 'info') {
    activityLog.unshift({
        message: message,
        type: type,
        timestamp: Date.now()
    });
    
    // Keep only last 20 activities
    if (activityLog.length > 20) {
        activityLog = activityLog.slice(0, 20);
    }
    
    updateActivityLog();
}

// Tab management
function showTab(tabName) {
    // Hide all tabs
    document.querySelectorAll('.tab-content').forEach(tab => {
        tab.classList.remove('active');
    });
    
    // Remove active class from all buttons
    document.querySelectorAll('.tab-btn').forEach(btn => {
        btn.classList.remove('active');
    });
    
    // Show selected tab
    document.getElementById(`${tabName}-tab`).classList.add('active');
    
    // Add active class to clicked button
    event.target.classList.add('active');
}

// UI update functions
function updateOverview() {
    const reputation = currentData.player.reputation;
    const bounty = currentData.player.bounty;
    
    document.getElementById('player-reputation').textContent = reputation.level;
    document.getElementById('player-xp').textContent = `${reputation.reputation} XP`;
    document.getElementById('player-bounty').textContent = `$${bounty}`;
    document.getElementById('active-outlaws').textContent = currentData.outlaws.length;
    document.getElementById('active-gangs').textContent = currentData.gangs.length;
}

function updateOutlawsList() {
    const container = document.getElementById('outlaws-list');
    const filter = document.getElementById('outlaw-filter').value;
    
    container.innerHTML = '';
    
    let filteredOutlaws = currentData.outlaws;
    if (filter !== 'all') {
        filteredOutlaws = currentData.outlaws.filter(outlaw => outlaw.type === filter);
    }
    
    filteredOutlaws.forEach(outlaw => {
        const item = document.createElement('div');
        item.className = 'entity-item';
        
        const healthPercent = Math.round((outlaw.health / outlaw.maxHealth) * 100);
        const healthColor = healthPercent > 75 ? '#32CD32' : healthPercent > 50 ? '#FFD700' : healthPercent > 25 ? '#FF4500' : '#DC143C';
        
        item.innerHTML = `
            <div class="entity-info">
                <div class="entity-name">${outlaw.name}</div>
                <div class="entity-details">
                    Distance: ${formatDistance(outlaw.distance)} | 
                    Health: <span style="color: ${healthColor}">${healthPercent}%</span> | 
                    Gang: ${outlaw.gang || 'Independent'}
                </div>
            </div>
            <div class="entity-actions">
                <button class="action-btn track" onclick="trackOutlaw('${outlaw.id}')">Track</button>
            </div>
        `;
        
        container.appendChild(item);
    });
    
    if (filteredOutlaws.length === 0) {
        container.innerHTML = '<div style="text-align: center; color: #cccccc; padding: 20px;">No outlaws found</div>';
    }
}

function updateGangsList() {
    const container = document.getElementById('gangs-list');
    container.innerHTML = '';
    
    currentData.gangs.forEach(gang => {
        const item = document.createElement('div');
        item.className = 'entity-item';
        
        item.innerHTML = `
            <div class="entity-info">
                <div class="entity-name">${gang.name}</div>
                <div class="entity-details">
                    Members: ${gang.memberCount} | 
                    Reputation: ${gang.reputation} | 
                    Territory Control
                </div>
            </div>
            <div class="entity-actions">
                <button class="action-btn track" onclick="trackGang('${gang.id}')">Track</button>
            </div>
        `;
        
        container.appendChild(item);
    });
    
    if (currentData.gangs.length === 0) {
        container.innerHTML = '<div style="text-align: center; color: #cccccc; padding: 20px;">No active gangs</div>';
    }
}

function updateBountiesList() {
    const container = document.getElementById('bounties-list');
    container.innerHTML = '';
    
    const bounties = Object.entries(currentData.bounties);
    
    bounties.forEach(([citizenid, bounty]) => {
        const item = document.createElement('div');
        item.className = 'entity-item';
        
        item.innerHTML = `
            <div class="entity-info">
                <div class="entity-name">Bounty Target</div>
                <div class="entity-details">
                    Amount: $${bounty.amount} | 
                    Reason: ${bounty.reason}
                </div>
            </div>
            <div class="entity-actions">
                <button class="action-btn" onclick="claimBounty('${citizenid}')">Claim</button>
            </div>
        `;
        
        container.appendChild(item);
    });
    
    if (bounties.length === 0) {
        container.innerHTML = '<div style="text-align: center; color: #cccccc; padding: 20px;">No active bounties</div>';
    }
}

function updateLootList() {
    const container = document.getElementById('loot-list');
    container.innerHTML = '';
    
    const lootDrops = Object.entries(currentData.lootDrops);
    
    lootDrops.forEach(([dropId, loot]) => {
        const item = document.createElement('div');
        item.className = 'entity-item';
        
        const typeColor = loot.type === 'legendary' ? '#FFD700' : 
                         loot.type === 'veteran' ? '#FF4500' : 
                         loot.type === 'experienced' ? '#32CD32' : '#CCCCCC';
        
        item.innerHTML = `
            <div class="entity-info">
                <div class="entity-name" style="color: ${typeColor}">
                    ${loot.type === 'treasure' ? 'Treasure Cache' : `${loot.type} Loot`}
                </div>
                <div class="entity-details">
                    Type: ${loot.type} | Available for collection
                </div>
            </div>
            <div class="entity-actions">
                <button class="action-btn track" onclick="trackLoot('${dropId}')">Track</button>
            </div>
        `;
        
        container.appendChild(item);
    });
    
    if (lootDrops.length === 0) {
        container.innerHTML = '<div style="text-align: center; color: #cccccc; padding: 20px;">No loot available</div>';
    }
}

function updateActivityLog() {
    const container = document.getElementById('activity-log');
    container.innerHTML = '';
    
    activityLog.slice(0, 10).forEach(activity => {
        const item = document.createElement('div');
        item.className = 'activity-item';
        item.innerHTML = `
            <span style="color: ${activity.type === 'success' ? '#32CD32' : activity.type === 'error' ? '#DC143C' : '#CCCCCC'}">
                ${activity.message}
            </span>
            <span style="float: right; font-size: 11px; color: #888;">
                ${formatTime(activity.timestamp)}
            </span>
        `;
        container.appendChild(item);
    });
}

// Combat UI functions
function updateCombatUI(data) {
    const healthPercent = (data.health / data.maxHealth) * 100;
    document.getElementById('health-fill').style.width = `${healthPercent}%`;
    document.getElementById('health-text').textContent = `${data.health}/${data.maxHealth}`;
    document.getElementById('accuracy-text').textContent = `Accuracy: ${data.accuracy.toFixed(1)}%`;
    document.getElementById('kills-text').textContent = `Kills: ${data.kills}`;
}

// Notification system
function showNotification(data) {
    const container = document.getElementById('notifications-container');
    const notification = document.createElement('div');
    notification.className = `notification ${data.type}`;
    
    notification.innerHTML = `
        <div class="notification-title">${data.title}</div>
        <div class="notification-message">${data.message}</div>
    `;
    
    container.appendChild(notification);
    
    // Auto remove after duration
    setTimeout(() => {
        notification.style.animation = 'slideOut 0.3s ease-in';
        setTimeout(() => {
            if (notification.parentNode) {
                notification.parentNode.removeChild(notification);
            }
        }, 300);
    }, data.duration || 5000);
}

// Action functions
function trackOutlaw(outlawId) {
    fetch(`https://${GetParentResourceName()}/trackOutlaw`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ outlawId: outlawId })
    });
    
    addActivity(`Tracking outlaw ${outlawId}`, 'info');
}

function trackGang(gangId) {
    // Implementation for gang tracking
    addActivity(`Tracking gang ${gangId}`, 'info');
}

function trackLoot(dropId) {
    // Implementation for loot tracking
    addActivity(`Tracking loot drop ${dropId}`, 'info');
}

function claimBounty(citizenid) {
    fetch(`https://${GetParentResourceName()}/claimBounty`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ citizenid: citizenid })
    });
    
    addActivity(`Attempting to claim bounty`, 'info');
}

function spawnOutlaw(outlawType) {
    fetch(`https://${GetParentResourceName()}/spawnOutlaw`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ outlawType: outlawType })
    });
    
    addActivity(`Spawning ${outlawType} outlaw`, 'info');
}

function spawnGang(gangName) {
    fetch(`https://${GetParentResourceName()}/spawnGang`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ gangName: gangName })
    });
    
    addActivity(`Spawning ${gangName} gang`, 'info');
}

function closeUI() {
    fetch(`https://${GetParentResourceName()}/closeUI`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({})
    });
}

// Event listeners
document.addEventListener('DOMContentLoaded', function() {
    // Initialize filter event listener
    document.getElementById('outlaw-filter').addEventListener('change', updateOutlawsList);
    
    // Initialize activity log
    updateActivityLog();
});

// NUI message handler
window.addEventListener('message', function(event) {
    const data = event.data;
    
    switch(data.type) {
        case 'toggleUI':
            document.getElementById('app').style.display = data.show ? 'block' : 'none';
            break;
            
        case 'updateData':
            currentData = data.data;
            updateOverview();
            updateOutlawsList();
            updateGangsList();
            updateBountiesList();
            updateLootList();
            break;
            
        case 'toggleCombatUI':
            document.getElementById('combat-ui').style.display = data.show ? 'block' : 'none';
            break;
            
        case 'updateCombatUI':
            updateCombatUI(data.data);
            break;
            
        case 'showNotification':
            showNotification(data.data);
            break;
    }
});

// Keyboard event handler
document.addEventListener('keydown', function(event) {
    if (event.key === 'Escape') {
        closeUI();
    }
});