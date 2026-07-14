Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class WindowHelper
{
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

    [DllImport("user32.dll")]
    public static extern bool ReleaseCapture();

    [DllImport("user32.dll")]
    public static extern IntPtr SendMessage(IntPtr hWnd, uint message, IntPtr wParam, IntPtr lParam);
}
"@

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="複製貼上小工具"
        Width="180" Height="92"
        WindowStyle="None"
        ResizeMode="NoResize"
        Topmost="True"
        ShowInTaskbar="False"
        Background="Transparent"
        AllowsTransparency="True"
        Opacity="0.72">
    <Border CornerRadius="12" Background="#F7F8FC" BorderBrush="#CBD5E1" BorderThickness="1" Padding="8">
        <Border.Effect>
            <DropShadowEffect BlurRadius="18" ShadowDepth="3" Opacity="0.28"/>
        </Border.Effect>
        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="24"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>

            <Grid Grid.Row="0" Background="Transparent" Name="TitleBar">
                <TextBlock Text="複製／貼上" FontSize="12" FontWeight="SemiBold" Foreground="#334155" VerticalAlignment="Center"/>
                <TextBlock Name="StatusText" Text="" FontSize="9" Foreground="#2563EB"
                           HorizontalAlignment="Right" Margin="0,0,25,0" VerticalAlignment="Center"/>
                <Button Name="CloseButton" Content="×" ToolTip="隱藏到右下角" Width="22" Height="22" HorizontalAlignment="Right"
                        FontSize="15" Foreground="#64748B" Background="Transparent" BorderThickness="0" Cursor="Hand"/>
            </Grid>

            <Grid Grid.Row="1" Margin="0,4,0,0">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>

                <Button Grid.Column="0" Name="CopyButton" Content="複製" Margin="0,0,3,0"
                        FontSize="17" FontWeight="Bold" Foreground="White" Background="#2563EB"
                        BorderThickness="0" Cursor="Hand"/>

                <Button Grid.Column="1" Name="PasteButton" Content="貼上" Margin="3,0,0,0"
                        FontSize="17" FontWeight="Bold" Foreground="White" Background="#16A34A"
                        BorderThickness="0" Cursor="Hand"/>
            </Grid>
        </Grid>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$copyButton = $window.FindName('CopyButton')
$pasteButton = $window.FindName('PasteButton')
$closeButton = $window.FindName('CloseButton')
$titleBar = $window.FindName('TitleBar')
$statusText = $window.FindName('StatusText')

$script:lastTargetWindow = [IntPtr]::Zero
$script:windowHandle = [IntPtr]::Zero
$currentProcessId = [uint32]$PID

$statusTimer = New-Object Windows.Threading.DispatcherTimer
$statusTimer.Interval = [TimeSpan]::FromSeconds(5)
$statusTimer.Add_Tick({
    $statusText.Text = ''
    $statusTimer.Stop()
})

function Show-Status([string]$message) {
    $statusTimer.Stop()
    $statusText.Text = $message
    $statusTimer.Start()
}

function Show-ToolWindow {
    if (-not $window.IsVisible) {
        $window.Show()
    }
    $window.WindowState = [System.Windows.WindowState]::Normal
    [void]$window.Activate()
}

function Hide-ToolWindow {
    $window.Hide()
}

function Update-TargetWindow {
    $foregroundWindow = [WindowHelper]::GetForegroundWindow()
    if ($foregroundWindow -eq [IntPtr]::Zero) { return }

    [uint32]$foregroundProcessId = 0
    [void][WindowHelper]::GetWindowThreadProcessId($foregroundWindow, [ref]$foregroundProcessId)
    if ($foregroundProcessId -ne $currentProcessId) {
        $script:lastTargetWindow = $foregroundWindow
    }
}

function Send-Shortcut([string]$shortcut, [string]$successMessage) {
    if ($script:lastTargetWindow -eq [IntPtr]::Zero) {
        Show-Status '請先點一下要操作的視窗'
        return
    }

    [void][WindowHelper]::SetForegroundWindow($script:lastTargetWindow)
    Start-Sleep -Milliseconds 120
    [System.Windows.Forms.SendKeys]::SendWait($shortcut)
    Show-Status $successMessage
}

$targetTimer = New-Object Windows.Threading.DispatcherTimer
$targetTimer.Interval = [TimeSpan]::FromMilliseconds(150)
$targetTimer.Add_Tick({ Update-TargetWindow })
$targetTimer.Start()

$trayMenu = New-Object System.Windows.Forms.ContextMenuStrip
$showTrayItem = $trayMenu.Items.Add('顯示懸浮工具')
$hideTrayItem = $trayMenu.Items.Add('隱藏懸浮工具')
[void]$trayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$exitTrayItem = $trayMenu.Items.Add('完全結束')

$trayIcon = New-Object System.Windows.Forms.NotifyIcon
$trayIcon.Icon = [System.Drawing.SystemIcons]::Application
$trayIcon.Text = '複製貼上小工具'
$trayIcon.ContextMenuStrip = $trayMenu
$trayIcon.Visible = $true

$showTrayItem.Add_Click({ Show-ToolWindow })
$hideTrayItem.Add_Click({ Hide-ToolWindow })
$exitTrayItem.Add_Click({ $window.Close() })
$trayIcon.Add_MouseClick({
    param($sender, $eventArgs)
    if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        if ($window.IsVisible) {
            Hide-ToolWindow
        }
        else {
            Show-ToolWindow
        }
    }
})

$copyButton.Add_Click({ Send-Shortcut '^c' '已複製' })
$pasteButton.Add_Click({ Send-Shortcut '^v' '已貼上' })
$closeButton.Add_Click({ Hide-ToolWindow })
$titleBar.Add_MouseLeftButtonDown({
    if ($script:windowHandle -ne [IntPtr]::Zero) {
        [void][WindowHelper]::ReleaseCapture()
        [void][WindowHelper]::SendMessage($script:windowHandle, 0x00A1, [IntPtr]2, [IntPtr]::Zero)
    }
})

$window.Add_MouseEnter({ $window.Opacity = 0.92 })
$window.Add_MouseLeave({ $window.Opacity = 0.72 })

$window.Add_SourceInitialized({
    $script:windowHandle = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
    $workArea = [System.Windows.SystemParameters]::WorkArea
    $window.Left = $workArea.Right - $window.Width - 20
    $window.Top = $workArea.Top + (($workArea.Height - $window.Height) / 2)
})

$window.Add_Closed({
    $targetTimer.Stop()
    $statusTimer.Stop()
    $trayIcon.Visible = $false
    $trayIcon.Dispose()
    $trayMenu.Dispose()
    $window.Dispatcher.InvokeShutdown()
})
$window.Show()
[System.Windows.Threading.Dispatcher]::Run()
