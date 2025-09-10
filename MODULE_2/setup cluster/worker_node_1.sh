#=================================
# STEP 1: Hostnames and Hosts File
#=================================
# On all three nodes (master and workers):

#master-node:
sudo hostnamectl set-hostname k8s-worker-node-1
bash
hostname

# Update /etc/hosts on all nodes:
sudo nano /etc/hosts

127.0.0.1 localhost

# Comment this line
# 127.0.1.1 ubuntu01

192.168.74.135 k8s-master-node
192.168.74.136 k8s-worker-node-1
192.168.74.137 k8s-worker-node-2

cat /etc/hosts

# Verify if /etc/hosts has been updated. 

# ==============================================
# STEP 2: Disable Swap & Enable IP Forwarding
# Run on all nodes:
# ==============================================

sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab

# Enable bridged traffic for iptables
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
br_netfilter
EOF

cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-ip6tables = 1
net.bridge.bridge-nf-call-iptables = 1
net.ipv4.ip_forward = 1
EOF

sudo sysctl --system

#===============================================
# STEP 3: Install Container Runtime (containerd)
# Run on all nodes:
#===============================================

sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg lsb-release

sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update
sudo apt-get install -y containerd


# Generate default config:
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml > /dev/null

# Enable SystemdCgroup:
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml

# Restart:
sudo systemctl restart containerd
sudo systemctl enable containerd
sudo systemctl status containerd

# =========================================================
# STEP 4: Install Kubernetes (kubelet, kubeadm, kubectl)
# Run on all nodes:
# =========================================================

sudo apt-get update && sudo apt-get install -y apt-transport-https ca-certificates curl gpg

sudo mkdir -p -m 755 /etc/apt/keyrings

curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.30/deb/Release.key | \
  sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] \
https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /" | \
  sudo tee /etc/apt/sources.list.d/kubernetes.list > /dev/null

sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl

# ================================================================ 
# STEP 8: Join Worker Nodes
# From the output of kubeadm init, you'll get a join command like:
# ================================================================

sudo kubeadm join 10.0.1.147:6443 --token uy37em.ugxj8uwi7dvajh7w \
        --discovery-token-ca-cert-hash sha256:77c31d3cba8ebf4df7fdee57635568b0f05d1d3d990e4fa02e52381c44c1b89b3

