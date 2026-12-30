# MECM lab on Linux

Run Microsoft's free **Windows 11 and Office 365 Deployment Lab Kit** on Linux (KVM), with no Windows host.
You get a domain controller, a gateway, a Configuration Manager site and up to four Windows 11 clients.

Nothing from Microsoft is included here. The scripts work on the kit you download yourself. Microsoft
supports the kit on Hyper-V only.

**You need:** 32 GB of memory, about 500 GB free on a Linux drive (ext4, not NTFS), and an Ubuntu-based distribution.

**Status:** tested start to finish on Ubuntu 24.04 with the December 2026 kit, up to two clients online in Configuration
Manager. Server conversion, startup and the client build also ran on Zorin OS 18.

## Install

```bash
sudo apt update
sudo apt install -y libvirt-daemon-system virt-manager swtpm swtpm-tools genisoimage ntfs-3g zpaq unzip git acl curl
sudo usermod -aG libvirt,kvm $USER
setfacl -m u:libvirt-qemu:x $HOME
```

Log out and back in.

```bash
git clone https://github.com/MECMwithShawn/mecm-lab-linux ~/mecm-lab-linux
```

## Build

1. Download the lab environment from the [Evaluation Center](https://www.microsoft.com/evalcenter/download-windows-11-office-365-lab-kit) and unpack it. zpaq must finish with `all OK`.

   ```bash
   mkdir -p ~/labkit && cd ~/labkit
   unzip ~/Downloads/Win11LabKit_Lab.zip
   zpaq x Microsoft365DeviceLabKit.zpaq -to extracted
   ```

2. Convert the servers, build the lab CD, and create the networks and server VMs.

   ```bash
   cd ~/mecm-lab-linux
   ./convert-kit.sh ~/labkit
   ./build-iso.sh
   ./define-lab.sh
   ```

3. In Virtual Machine Manager, start **HYD-DC1**, then **HYD-GW1**, then **HYD-CM1**. Sign in to DC1 as
   `CORP\LabAdmin` (the password is in Microsoft's setup guide) and run this in PowerShell as administrator.
   It sets up all three servers and restarts them, which takes about 20 minutes. GW1's gateway
   service starts late, so give the internet connection about five more minutes after the last restart.

   ```powershell
   powershell -ExecutionPolicy Bypass -File D:\lab-setup.ps1
   ```

4. Build the clients. Then, with all three servers running, start **HYD-CLIENT1** and **HYD-CLIENT2**. Each
   one restarts a few times and shuts itself down when it's finished, in about 30 to 50 minutes.
   If one stops with "Something went wrong" while it checks for updates, click **Skip**.

   ```bash
   ./build-clients.sh ~/labkit
   ```

5. Recommended: on DC1, install the guest tools on every client through group policy.

   ```powershell
   powershell -ExecutionPolicy Bypass -File D:\new-guest-integration-gpo.ps1
   ```

   Optional: `D:\new-update-gpo.ps1` pauses internet Windows Updates across the lab.

## Checkpoints

The VM must be shut down first.

```bash
./checkpoint.sh create HYD-CLIENT1 clean
./checkpoint.sh revert HYD-CLIENT1 clean
./checkpoint.sh list   HYD-CLIENT1
```

## Good to know

- **Files** go to `~/mecm-lab`. To use another folder, set `LAB` for every command: `export LAB=/data/mecm-lab`.
- **Existing VMs are safe.** The scripts stop if a VM with the same name already exists.
- **More clients:** run `./build-clients.sh ~/labkit 4`. CLIENT3 and CLIENT4 stay in a workgroup, as in Microsoft's lab.
- **Networks:** HYD-CorpNet (`10.0.0.0/24`) is private. HYD-InterNet (`192.168.16.0/24`) reaches the internet through your computer.
- **Time zone:** every VM uses Pacific time, because the kit's servers do.
- **Logs:** each server writes `C:\lab-setup.log`.
- **Client Activity** in Configuration Manager can stay empty for a while. The green check mark already means the client is online.
- **Won't work here:** Credential Guard and Application Guard, which need nested virtualization.
- **Lab only.** The clients keep the kit's published password in their setup files. Keep the lab off production networks.

## License

[MIT](LICENSE) for these scripts. Microsoft's lab kit has its own terms.
