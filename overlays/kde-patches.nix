{ kde-kwin, kde-task-manager }:

_final: prev: {
  kdePackages = prev.kdePackages.overrideScope (_kfinal: kprev: {
    kwin = kprev.kwin.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        patch -Np1 -F0 -i ${kde-kwin}/swap-gesture-fingers.patch
        patch -Np1 -F0 -i ${kde-kwin}/screen-edge-corners.patch
        patch -Np1 -F0 -i ${kde-kwin}/virtual-desktops-debug.patch
        patch -Np1 -F0 -i ${kde-kwin}/virtual-desktops-fix.patch
        patch -Np1 -F0 -i ${kde-kwin}/evdi-resume-fix.patch
      '';
    });

    plasma-desktop = kprev.plasma-desktop.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        patch -d applets/taskmanager -Np1 -F0 -i ${kde-task-manager}/fullheight-launchers.patch
      '';
    });
  });
}
