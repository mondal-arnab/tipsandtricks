# Build a .NET MAUI Android app on Linux

This guide covers setting up a .NET MAUI Android project with C# on Ubuntu or
Linux Mint, building it, running it in an Android Virtual Device (AVD), adding
a list, troubleshooting, and installing a package on a physical Android device.

> **Scope:** Linux is a supported host for the Android target. MAUI on Linux is
> Android-only; use Windows or macOS to target the other MAUI platforms. These
> steps use the .NET CLI, Android Studio, and optionally Visual Studio Code.

Commands below use .NET 10 (`net10.0-android`). Keep the SDK and target framework
versions aligned with the MAUI release you install.

## Helper scripts

The scripts are in this topic folder:

- `setup.sh` installs the .NET 10 SDK, JDK 17, MAUI Android workload, VS Code,
  and Android 16/API 36 SDK packages when Android Studio's `sdkmanager` is
  available.
- `build.sh` restores and builds the Android target.
- `run.sh` lists available AVDs, starts the selected one, waits for boot, then
  deploys and launches the app.

Install Android Studio manually from its official download first, complete its
first-run setup, and install **Android SDK Command-line Tools (latest)** from
SDK Manager. The script leaves Android Studio's version and desktop install
location to you; once its `sdkmanager` is available, the script installs the
API 36 SDK packages. Then, from the repository root:

```bash
chmod +x topics/maui-android-linux/{setup,build,run}.sh
./topics/maui-android-linux/setup.sh
```

The setup script installs VS Code from Microsoft's official Debian package if
it isn't already installed. In VS Code, install Microsoft's **C# Dev Kit** and
**.NET MAUI** extensions. After creating the project below, run the other
scripts from the repository root, passing the project directory:

```bash
./topics/maui-android-linux/build.sh HelloMaui
./topics/maui-android-linux/run.sh HelloMaui
```

The run script uses Google's `android emulator` CLI when installed; otherwise,
it uses the Android SDK's `emulator` command.

## 1. Install the .NET SDK

Install the SDK, not just the runtime. The install script works on both Ubuntu
and Linux Mint and installs .NET for your user:

```bash
mkdir -p "$HOME/.local/bin"
curl -fsSL https://dot.net/v1/dotnet-install.sh -o "$HOME/.local/bin/dotnet-install.sh"
chmod +x "$HOME/.local/bin/dotnet-install.sh"
"$HOME/.local/bin/dotnet-install.sh" --channel 10.0
```

Add these lines to `~/.bashrc` (or the startup file for your shell), then open a
new terminal or run `source ~/.bashrc`:

```bash
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$DOTNET_ROOT/tools:$PATH"
```

Check the installation:

```bash
dotnet --version
dotnet --list-sdks
```

## 2. Install the MAUI Android workload

```bash
dotnet workload install maui-android
dotnet workload list
```

The workload list should include `maui-android`.

## 3. Install Java and Android tooling

Install a JDK version supported by your MAUI release. For the .NET 10 Android
setup, use JDK 17; Ubuntu and Mint provide OpenJDK 17:

```bash
sudo apt update
sudo apt install -y openjdk-17-jdk
java -version
javac -version
```

Install [Android Studio](https://developer.android.com/studio) using the
official Linux download. Launch `studio.sh` from the extracted installation
and complete its first-run setup wizard. In **More Actions > SDK Manager**,
install **Android SDK Command-line Tools (latest)**. .NET 10's Android tooling uses
the 36.1.x release line, so Android API 36 is a suitable SDK and emulator
image for this guide. API 36 isn't a requirement for every app; the project
target remains `net10.0-android`.

Set the Android SDK and Java paths in `~/.bashrc`. If your SDK Manager shows a
different SDK path, use that path instead:

```bash
export ANDROID_HOME="$HOME/Android/Sdk"
export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
export PATH="$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin"
```

Reload the shell configuration and check that the tools are visible:

```bash
source ~/.bashrc
echo "$ANDROID_HOME"
echo "$JAVA_HOME"
adb version
sdkmanager --version
```

Accept Android SDK licenses:

```bash
sdkmanager --licenses
```

Install API 36 SDK components and an x86_64 Google APIs image (for an x86_64
Linux machine):

```bash
sdkmanager --install \
  "platform-tools" \
  "platforms;android-36" \
  "build-tools;36.0.0" \
  "emulator" \
  "system-images;android-36;google_apis;x86_64"
```

If needed, the .NET Android workload can install/update required Android
dependencies at the paths above:

```bash
dotnet build -t:InstallAndroidDependencies \
  -f net10.0-android \
  -p:AndroidSdkDirectory="$ANDROID_HOME" \
  -p:AcceptAndroidSDKLicenses=True
```

## 4. Create and build a project

Create a new MAUI app and build its Android target:

```bash
dotnet new maui -n HelloMaui
cd HelloMaui
dotnet restore
dotnet build -f net10.0-android
```

The MAUI template creates a cross-platform project. On Linux, select the
Android target framework (`net10.0-android`) for build and run commands.

## 5. Add a list to the app

For new MAUI apps, use `CollectionView` for a scrollable list; it is the
recommended, more flexible alternative to the older `ListView`.

Replace `MainPage.xaml` with:

```xml
<?xml version="1.0" encoding="utf-8" ?>
<ContentPage
    xmlns="http://schemas.microsoft.com/dotnet/2021/maui"
    xmlns:x="http://schemas.microsoft.com/winfx/2009/xaml"
    x:Class="HelloMaui.MainPage">
    <VerticalStackLayout Padding="24" Spacing="12">
        <Label Text="My list" FontSize="24" />
        <CollectionView ItemsSource="{Binding Items}">
            <CollectionView.ItemTemplate>
                <DataTemplate>
                    <Label Text="{Binding .}" Padding="8" />
                </DataTemplate>
            </CollectionView.ItemTemplate>
        </CollectionView>
    </VerticalStackLayout>
</ContentPage>
```

Replace `MainPage.xaml.cs` with:

```csharp
using System.Collections.ObjectModel;

namespace HelloMaui;

public partial class MainPage : ContentPage
{
    public ObservableCollection<string> Items { get; } = new()
    {
        "First item",
        "Second item",
        "Third item"
    };

    public MainPage()
    {
        InitializeComponent();
        BindingContext = this;
    }
}
```

If you specifically need the older `ListView` control, replace the
`CollectionView` in the XAML with:

```xml
<ListView ItemsSource="{Binding Items}">
    <ListView.ItemTemplate>
        <DataTemplate>
            <TextCell Text="{Binding .}" />
        </DataTemplate>
    </ListView.ItemTemplate>
</ListView>
```

Build again:

```bash
dotnet build -f net10.0-android
```

## 6. Create an AVD and run the app

1. In Android Studio, open **More Actions > Virtual Device Manager** (or
   **Tools > Device Manager**) and create a virtual device. Choose an x86_64
   device profile and the **Android 16 / API 36 Google APIs** system image.
   The system image must be installed first; the `sdkmanager` command above
   installs it.
2. List your configured AVDs. Google's Android CLI is the preferred command:

   ```bash
   android emulator list
   ```

   If you don't have the Android CLI installed, list them with the SDK emulator
   tool instead:

   ```bash
   emulator -list-avds
   ```

3. Start the selected AVD and wait for it to finish booting:

   ```bash
   android emulator start AVD_NAME
   ```

   Without the Android CLI, use `emulator -avd AVD_NAME`. The Android CLI start
   command waits for the emulator to be ready; with the SDK emulator command,
   check `adb devices`, then query the boot state (replace the serial with
   yours):

   ```bash
   adb -s emulator-5554 shell getprop sys.boot_completed
   ```

   Wait until the command returns `1`.

4. Confirm the emulator is online and run the app:

   ```bash
   adb devices
   dotnet build -t:Run -f net10.0-android -p:AdbTarget=emulator-5554
   ```

   Use the serial shown by `adb devices` in place of `emulator-5554`. The
   `run.sh` helper lists AVDs, starts the one you choose, waits for boot, and
   selects the matching emulator automatically.

## 7. Debug and troubleshoot

For IDE debugging, install [Visual Studio Code](https://code.visualstudio.com/)
and the Microsoft C# Dev Kit and .NET MAUI extensions. Open the project folder,
start the AVD, select it as the Android debug target, and press **F5**. You can
also build and deploy from the terminal as shown above.

Useful checks:

```bash
dotnet workload list
dotnet workload restore
echo "$JAVA_HOME"
echo "$ANDROID_HOME"
adb devices
```

Common problems:

- **SDK or JDK not found:** Confirm `ANDROID_HOME` and `JAVA_HOME` point to the
  actual installations, and that `platform-tools` and `cmdline-tools/latest/bin`
  are on `PATH`. Restart the terminal after editing `~/.bashrc`.
- **Missing SDK packages or license errors:** Open Android Studio's SDK Manager
  to install the required platform/build-tools, then run `sdkmanager --licenses`.
- **Device says `unauthorized`:** Unlock the phone and accept its USB debugging
  prompt. For an AVD, wait until Android has finished booting, then retry
  `adb devices`.
- **AVD is very slow or will not start:** Enable hardware virtualization in
  firmware and make sure Linux KVM is available. An x86_64 Linux host should
  use a compatible x86_64 system image. If virtualization is enabled but
  `/dev/kvm` is missing, install KVM support and add your user to its group:

  ```bash
  sudo apt install -y qemu-kvm
  sudo usermod -aG kvm "$USER"
  ```

  Log out and back in for the group change to take effect.
- **Build fails after changing SDK/workload versions:** Check that the selected
  target framework and installed MAUI workload match, then run
  `dotnet workload restore` and `dotnet build -f net10.0-android` again.
- **App crashes on launch:** Read the Android runtime log while reproducing it:

  ```bash
  adb logcat -s AndroidRuntime
  ```

- **Need more build detail:** Re-run the failing build with diagnostic logging:

  ```bash
  dotnet build -f net10.0-android -v:diag
  ```

## 8. Package the app

For a quick debug APK, build the Android target and locate the generated
package. `AndroidBuildApplicationPackage` asks the build to produce an APK:

```bash
dotnet build -f net10.0-android -p:AndroidBuildApplicationPackage=true
find bin/Debug/net10.0-android -type f -name '*.apk'
```

For a release APK, create a signing key once. Keep the keystore and its
password private and backed up; do not commit them to the repository.

```bash
mkdir -p "$HOME/.android"
keytool -genkeypair -v \
  -keystore "$HOME/.android/hellomaui.keystore" \
  -alias hellomaui \
  -keyalg RSA -keysize 2048 -validity 10000
```

Set the signing password in the current terminal without putting it in the
command history:

```bash
read -rsp "Keystore password: " ANDROID_SIGNING_PASSWORD
echo
export ANDROID_SIGNING_PASSWORD
```

Publish a signed APK (replace the alias if you chose a different one):

```bash
dotnet publish -f net10.0-android -c Release \
  -p:AndroidPackageFormats=apk \
  -p:AndroidKeyStore=true \
  -p:AndroidSigningKeyStore="$HOME/.android/hellomaui.keystore" \
  -p:AndroidSigningKeyAlias=hellomaui \
  -p:AndroidSigningKeyPass=env:ANDROID_SIGNING_PASSWORD \
  -p:AndroidSigningStorePass=env:ANDROID_SIGNING_PASSWORD
```

Before sharing the app, set a unique reverse-domain `ApplicationId` and the
display name/version in the MAUI `.csproj` file. Keep the same signing key for
future updates to the same app.

The published APK is under `bin/Release/net10.0-android/publish/`. Find it with:

```bash
find bin/Release/net10.0-android/publish -type f -name '*.apk'
```

An APK can be installed directly on a device. An AAB is intended for store
distribution and cannot be installed by tapping it like an APK.

## 9. Install or copy it to a physical device

On the Android device, enable **Developer options** and **USB debugging**.
Connect it by USB, approve the debugging prompt, and check its status:

```bash
adb devices
```

Install or update the APK over USB (replace the path with the APK you found):

```bash
adb install -r path/to/your-app.apk
```

Alternatively, copy the APK to the device's Downloads folder:

```bash
adb push path/to/your-app.apk /sdcard/Download/
```

Open the APK from Downloads on the device to install it. Android may ask you to
allow installs from that file manager; only enable this for a source you trust.

## References

- [Install .NET MAUI and configure Android on Linux](https://learn.microsoft.com/dotnet/maui/get-started/installation)
- [Install .NET on Ubuntu](https://learn.microsoft.com/dotnet/core/install/linux-ubuntu-install)
- [.NET Android build targets and dependency setup](https://learn.microsoft.com/dotnet/android/building-apps/build-targets)
- [Android Studio installation](https://developer.android.com/studio/install)
- [Android 16 / API 36 SDK setup](https://developer.android.com/about/versions/16/setup-sdk)
- [Android CLI emulator commands](https://developer.android.com/tools/agents/android-cli/commands/emulator)
- [.NET 10 Android 36.1.53 release](https://github.com/dotnet/android/releases/tag/36.1.53)
- [MAUI CollectionView](https://learn.microsoft.com/dotnet/maui/user-interface/controls/collectionview)
- [Publish a MAUI Android app from the command line](https://learn.microsoft.com/dotnet/maui/android/deployment/publish-cli)
