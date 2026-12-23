{ lib, pkgs, ... }:
let
  power-limit = pkgs.writeShellApplication {
    name = "power-limit";
    runtimeInputs = with pkgs; [ coreutils gnused ];
    text = builtins.readFile ../files/power-limit.sh;
  };
  charge-mode = pkgs.writeShellApplication {
    name = "charge-mode";
    runtimeInputs = with pkgs; [ coreutils gnugrep ];
    text = builtins.readFile ../files/charge-mode.sh;
  };
in
{
  services = {
    thermald.enable = true;
    intel-lpmd.enable = true;
    upower.enable = true;
    tuned = {
      enable = true;
      ppdSupport = true; # so the desktop's power profile switch works
      ppdSettings.profiles = {
        power-saver = "powersave";
        balanced = "balanced";
        performance = "laptop-performance";
      };
      # The standard one, throughput-performance, is for servers and keeps the CPU at maximum all the time
      profiles.laptop-performance = {
        main = {
          summary = "Performance mode that still lets an idle CPU slow down";
          include = "balanced";
        };
        cpu = {
          energy_perf_bias = "performance";
          # 0 = always fast, 255 = always frugal. Measured: 32 idles about 2 W lower than 0;
          # 64 and up save nothing more and make short jobs twice as slow.
          energy_performance_preference = 32;
        };
        acpi.platform_profile = "performance";
      };
    };
    power-profiles-daemon.enable = false;

    udev.extraRules = ''
      SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", RUN+="${pkgs.systemd}/bin/systemctl --no-block restart power-limit.service"
      SUBSYSTEM=="powercap", KERNEL=="intel-rapl*", RUN+="${pkgs.coreutils}/bin/chmod a+r /sys/%p/energy_uj"
    '';
  };

  environment.systemPackages = [ power-limit charge-mode ];
  # Dux may change the power limit and the charging mode without asking for a password
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      var program = action.lookup("program");
      if (action.id == "org.freedesktop.policykit.exec" &&
          ["/run/current-system/sw/bin/power-limit", "${lib.getExe power-limit}",
           "/run/current-system/sw/bin/charge-mode", "${lib.getExe charge-mode}"].indexOf(program) >= 0 &&
          subject.local && subject.active && subject.isInGroup("wheel"))
        return polkit.Result.YES;
    });
  '';
  systemd.services.power-limit = {
    description = "Apply the saved power limit";
    after = [ "thermald.service" "tuned.service" "suspend.target" "hibernate.target" "hybrid-sleep.target" ];
    wantedBy = [ "multi-user.target" "suspend.target" "hibernate.target" "hybrid-sleep.target" ];
    unitConfig.ConditionPathExists = "/sys/class/powercap/intel-rapl:0";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe power-limit} apply";
    };
  };
}
