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

  preflight do
    apps.each_key do |app|
      desktop = desktop_dir/"wpsoffice-cn-linux-#{app}.desktop"
      raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?
    end

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    files = ["./opt/kingsoft/wps-office/office6", "./opt/kingsoft/wps-office/templates"]
    apps.each do |app, (_, icon)|
      files << "./usr/bin/#{app}"
      files << "./usr/share/icons/hicolor/128x128/apps/wps-office2023-#{icon}main.png"
    end
    system_command "/usr/bin/tar", args: ["-xJf", staged_path/"data.tar.xz", "-C", staged_path, *files]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]

    apps.each do |app, (name, icon)|
      wrapper = staged_path/"usr/bin/#{app}"
      script = wrapper.read
      script = script.sub('gBinPath=$(dirname "$0")',
                          'gBinPath="$(dirname -- "$(readlink -f -- "$0")")/../../opt/kingsoft/wps-office"')
      script = script.sub("gInstallPath=/opt/kingsoft/wps-office", 'gInstallPath=${gBinPath}')
      wrapper.write script
      exec_path = wrapper.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
      icon_path = staged_path/"usr/share/icons/hicolor/128x128/apps/wps-office2023-#{icon}main.png"
      (staged_path/"wpsoffice-cn-linux-#{app}.desktop").write <<~EOS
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
