cask "wpsoffice-cn-linux" do
  version "12.1.2.30327"
  sha256 "7b3b25acb55f66471981e2884990c235013feb097214e833815eb6cc19e988be"

  filename = "wps-office_#{version}_amd64.deb"
  url "https://mirrors.163.com/ubuntukylin/pool/partner/#{filename}"
  name "WPS Office 中文版"
  desc "Chinese WPS Office suite for Linux"
  homepage "https://www.wps.cn/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  apps = {
    "wps"    => ["WPS 文字", "wps"],
    "et"     => ["WPS 表格", "et"],
    "wpp"    => ["WPS 演示", "wpp"],
    "wpspdf" => ["WPS PDF", "pdf"],
  }
  desktop_dir = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications"

  stage = staged_path
  preflight_steps do
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", stage/filename, "data.tar.xz"], chdir: stage
    files = ["./opt/kingsoft/wps-office/office6", "./opt/kingsoft/wps-office/templates"]
    apps.each do |app, (_, icon)|
      files << "./usr/bin/#{app}"
      files << "./usr/share/icons/hicolor/128x128/apps/wps-office2023-#{icon}main.png"
    end
    run "/usr/bin/tar", args: ["-xJf", stage/"data.tar.xz", "-C", stage, *files]
    remove [stage/filename, stage/"data.tar.xz"]

    apps.each do |app, (name, icon)|
      wrapper = stage/"usr/bin/#{app}"
      inreplace wrapper, 'gBinPath=$(dirname "$0")',
                'gBinPath="$(dirname -- "$(readlink -f -- "$0")")/../../opt/kingsoft/wps-office"',
                audit_result: false, global: false
      inreplace wrapper, "gInstallPath=/opt/kingsoft/wps-office", 'gInstallPath=${gBinPath}',
                audit_result: false, global: false
      exec_path = wrapper.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
      icon_path = stage/"usr/share/icons/hicolor/128x128/apps/wps-office2023-#{icon}main.png"
      write_file stage/"wpsoffice-cn-linux-#{app}.desktop", <<~EOS
        [Desktop Entry]
        Type=Application
        Name=#{name}
        Exec="#{exec_path}" %U
        Icon=#{icon_path}
        Terminal=false
        Categories=Office;
        StartupWMClass=#{app}
      EOS
    end
  end

  apps.each_key do |app|
    binary "usr/bin/#{app}", target: app
    artifact "wpsoffice-cn-linux-#{app}.desktop",
             target: "#{desktop_dir}/wpsoffice-cn-linux-#{app}.desktop"
  end
end
