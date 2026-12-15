{ pkgs, ... }:

{
  boot.extraModprobeConfig = ''
    options kvm_intel nested=1
  '';

  users.users.<yourusername>.extraGroups = [
    "libvirtd"
    "kvm"
    "disk"
  ];

  programs.virt-manager.enable = true;

  # 使用 NixOS 默认的单体 libvirtd；由模块管理工具路径、固件和 sockets。
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      vhostUserPackages = [ pkgs.virtiofsd ];
      swtpm.enable = true;
      # 保留本机物理磁盘直通权限；不额外禁用 QEMU 的挂载命名空间。
      verbatimConfig = ''
        cgroup_device_acl = [
          "/dev/null", "/dev/full", "/dev/zero", "/dev/random", "/dev/urandom",
          "/dev/ptmx", "/dev/kvm", "/dev/rtc", "/dev/hpet",
          "/dev/sdb", "/dev/sdb1", "/dev/sda", "/dev/sda1"
        ]
      '';
    };
  };

  hardware.ksm = {
    enable = true;
    sleep = 500;
  };
}
