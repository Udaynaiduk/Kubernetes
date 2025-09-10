#=================================
# STEP 1: Hostnames and Hosts File
#=================================
# On all three nodes (master and workers):

#master-node:
sudo hostnamectl set-hostname k8s-master-node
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


# =================================
# STEP 5: Initialize Master Node
# Run only on master node:
# =================================

# Use correct CIDR for your CNI plugin. You used 172.31.0.196/16 which is a single IP, not a CIDR block. Use:
sudo kubeadm init --pod-network-cidr=10.244.0.0/16
# (10.244.0.0/16 is for Flannel — change if using Calico or others.)

# NOTE: If the "kubeadm join" command was not saved earlier, we can retriver it using the following command:

kubeadm token create --print-join-command

# =========================================
# STEP 6: Set up kubeconfig (Master Only)
# =========================================
mkdir -p $HOME/.kube

sudo cp /etc/kubernetes/admin.conf $HOME/.kube/config

sudo chown $(id -u):$(id -g) $HOME/.kube/config

export KUBECONFIG=$HOME/.kube/config

# =================================================
# STEP 7: Deploy Pod Network Add-On (e.g., Flannel)
# =================================================

kubectl apply -f https://raw.githubusercontent.com/flannel-io/flannel/v0.24.3/Documentation/kube-flannel.yml

kubectl get nodes
