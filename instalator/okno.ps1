# Okno instalatora modów. Zaznaczone mody są w grze, odznaczone nie: jeden przycisk instaluje, aktualizuje i usuwa.
param(
    [string]$GameDir = "", [string]$Katalog = "", [string]$Paczki = "",
    [string]$Zrzut = "", [string]$Zaznacz = "", [switch]$Kliknij   # testy: ustaw pola, kliknij, zapisz obraz okna i zamknij
)
. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "menedzer.ps1") -GameDir $GameDir -Katalog $Katalog -Paczki $Paczki -TylkoFunkcje
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Mody do Silksonga" Width="640" SizeToContent="Height" ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        Background="#050D10" Foreground="#EFE8D6" FontFamily="Segoe UI" FontSize="15">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#EFE8D6"/><Setter Property="Background" Value="Transparent"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="#5C6B6B" BorderThickness="1" CornerRadius="2" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#D8B25A"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#D8B25A"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <StackPanel Margin="34,26,34,28">
    <TextBlock Text="Mody do Silksonga" FontFamily="Georgia" FontSize="30"/>
    <TextBlock Text="Zaznacz, co chcesz mieć w grze. Odznaczony mod zostanie usunięty." Foreground="#C3CFCB" Margin="0,6,0,18" TextWrapping="Wrap"/>
    <StackPanel x:Name="Lista"/>
    <DockPanel Margin="0,18,0,0">
      <Button x:Name="Zmien" DockPanel.Dock="Right" Content="Zmień folder" Padding="14,6" Margin="14,0,0,0"/>
      <TextBlock x:Name="Folder" Foreground="#C3CFCB" FontSize="13" TextWrapping="Wrap" VerticalAlignment="Center"/>
    </DockPanel>
    <Button x:Name="Zrob" Background="#EFE8D6" Foreground="#050D10" FontWeight="Bold" FontSize="17" Padding="20,12" Margin="0,18,0,0"/>
    <TextBlock x:Name="Stan" Margin="0,14,0,0" TextWrapping="Wrap" MinHeight="42" Foreground="#C3CFCB"/>
  </StackPanel>
</Window>
"@
$win = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$ui = @{}; foreach ($n in "Lista", "Zmien", "Folder", "Zrob", "Stan") { $ui[$n] = $win.FindName($n) }
$script:game = $null; $script:rows = @(); $script:busy = $false

function Refresh-Ui { $win.Dispatcher.Invoke([Action] { }, [Windows.Threading.DispatcherPriority]::Background) }
function Say([string]$t, [string]$color = "#C3CFCB") { $ui.Stan.Text = $t; $ui.Stan.Foreground = $color; Refresh-Ui }
function Plural([int]$n, [string]$one, [string]$few, [string]$many) {
    if ($n -eq 1) { return "$n $one" }
    if (($n % 10) -in 2..4 -and ($n % 100) -notin 12..14) { return "$n $few" }
    return "$n $many"
}

# Co zrobi przycisk przy obecnym zaznaczeniu.
function Get-Plan {
    $on = @($script:rows | Where-Object { $_.Box.IsChecked })
    return @{
        Nowe = @($on | Where-Object { -not $_.Jest -and $_.Wydanie })
        Aktualizacje = @($on | Where-Object { $_.Jest -and $_.Wydanie -and $_.Wydanie.Wersja -gt $_.Jest })
        Usun = @($script:rows | Where-Object { $_.Jest -and -not $_.Box.IsChecked })
    }
}
function Update-Button {
    $p = Get-Plan
    $t = @()
    if ($p.Nowe.Count) { $t += "zainstaluj " + (Plural $p.Nowe.Count "mod" "mody" "modów") }
    if ($p.Aktualizacje.Count) { $t += "zaktualizuj " + (Plural $p.Aktualizacje.Count "mod" "mody" "modów") }
    if ($p.Usun.Count) { $t += "usuń " + (Plural $p.Usun.Count "mod" "mody" "modów") }
    $s = $t -join ", "
    $ui.Zrob.Content = if ($s) { $s.Substring(0, 1).ToUpper() + $s.Substring(1) } else { "Nic do zmiany" }
    $ui.Zrob.IsEnabled = [bool]($s -and $script:game -and -not $script:busy)
}

function Show-Mods {
    $ui.Folder.Text = if ($script:game) { "Gra: $script:game" } else { "Nie widzę gry. Wskaż folder z plikiem $($Mod.gra.exe).exe." }
    $problem = $null
    $script:rows = @(foreach ($m in $Mod.mody) {
        $have = if ($script:game) { Get-InstalledVersion $script:game $m }
        $rel = $null
        if (-not $problem) { try { $rel = Get-Release $m } catch { $problem = $_.Exception.Message } }
        [pscustomobject]@{ M = $m; Jest = $have; Wydanie = $rel; Box = $null }
    })
    $ui.Lista.Children.Clear()
    foreach ($r in $script:rows) {
        $box = New-Object Windows.Controls.CheckBox
        $box.IsChecked = [bool]$r.Jest
        $box.IsEnabled = [bool]($r.Jest -or $r.Wydanie)
        $box.Foreground = "#EFE8D6"; $box.VerticalContentAlignment = "Top"; $box.Padding = "12,0,0,0"; $box.Cursor = "Hand"
        [Windows.Automation.AutomationProperties]::SetName($box, $r.M.nazwa)
        $text = New-Object Windows.Controls.StackPanel; $text.Margin = "0,-5,0,0"
        $state = if ($r.Jest -and $r.Wydanie -and $r.Wydanie.Wersja -gt $r.Jest) { "Masz $($r.Jest), jest nowsza wersja $($r.Wydanie.Wersja)" }
            elseif ($r.Jest) { "W grze, wersja $($r.Jest)" }
            elseif ($r.Wydanie) { "Wersja $($r.Wydanie.Wersja)" }
            elseif ($problem) { "Nie udało się sprawdzić wydania" }
            else { "Jeszcze bez publicznego wydania" }
        foreach ($l in @($r.M.nazwa, 19, "#EFE8D6"), @($r.M.skrot, 14, "#C3CFCB"), @($state, 13, "#D8B25A")) {
            $b = New-Object Windows.Controls.TextBlock
            $b.Text = $l[0]; $b.FontSize = $l[1]; $b.Foreground = $l[2]; $b.TextWrapping = "Wrap"; $b.MaxWidth = 510; $b.HorizontalAlignment = "Left"
            [void]$text.Children.Add($b)
        }
        $box.Content = $text
        $box.Add_Click({ Update-Button })
        $frame = New-Object Windows.Controls.Border
        $frame.BorderBrush = "#24343A"; $frame.BorderThickness = "0,1,0,0"; $frame.Padding = "2,16,0,14"; $frame.Child = $box
        [void]$ui.Lista.Children.Add($frame)
        $r.Box = $box
    }
    Update-Button
    if ($problem) { Say $problem "#E89A7A" }
}

$ui.Zmien.Add_Click({
    $d = New-Object Windows.Forms.FolderBrowserDialog
    $d.Description = "Wskaż folder gry (ten z plikiem $($Mod.gra.exe).exe)"
    if ($d.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { return }
    if (-not (Test-GameDir $d.SelectedPath)) { Say "W tym folderze nie ma gry $($Mod.gra.nazwa)." "#E89A7A"; return }
    $script:game = $d.SelectedPath
    Say ""; Show-Mods
})

$apply = {
    $p = Get-Plan
    $script:busy = $true
    Update-Button; $ui.Zmien.IsEnabled = $false; $ui.Lista.IsEnabled = $false
    $say = { param($t) Say $t }
    $done = $null
    try {
        $in = @($p.Nowe + $p.Aktualizacje | ForEach-Object { $_.M })
        if ($in.Count) { Install-Mods $script:game $in $say }
        if ($p.Usun.Count) { Remove-Mods $script:game @($p.Usun | ForEach-Object { $_.M }) $say }
        $done = if ($in.Count) { "Gotowe. Uruchom grę: ustawienia modów są w zakładce Mody w menu." } else { "Gotowe. Usunięte razem z ustawieniami." }
    } catch { $wrong = $_.Exception.Message }
    $script:busy = $false; $ui.Zmien.IsEnabled = $true; $ui.Lista.IsEnabled = $true
    Show-Mods
    if ($done) { Say $done "#8FD3B0" } else { Say $wrong "#E89A7A" }
}
$ui.Zrob.Add_Click($apply)

$win.Add_ContentRendered({
    try {
        Say "Sprawdzam mody..."
        $script:Mod = Get-Catalog
        $script:game = try { Find-GameDir } catch { $null }
        Show-Mods
        if ($ui.Stan.Text -eq "Sprawdzam mody...") { Say "" }
    } catch { Say $_.Exception.Message "#E89A7A" }
    if (-not $Zrzut) { return }
    if ($Zaznacz) { foreach ($r in $script:rows) { $r.Box.IsChecked = ($Zaznacz -split ',') -contains $r.M.folder } ; Update-Button }
    if ($Kliknij -and $ui.Zrob.IsEnabled) { & $apply }
    Refresh-Ui; $win.UpdateLayout()
    $root = $win.Content
    $img = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int](($root.ActualWidth + 68) * 2)), ([int](($root.ActualHeight + 54) * 2)), 192, 192, ([Windows.Media.PixelFormats]::Pbgra32)
    $bg = New-Object Windows.Media.DrawingVisual
    $dc = $bg.RenderOpen()
    $dc.DrawRectangle($win.Background, $null, (New-Object Windows.Rect 0, 0, ($root.ActualWidth + 68), ($root.ActualHeight + 54)))
    $dc.DrawRectangle((New-Object Windows.Media.VisualBrush $root), $null, (New-Object Windows.Rect 34, 26, $root.ActualWidth, $root.ActualHeight))
    $dc.Close(); $img.Render($bg)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($img))
    $f = [IO.File]::Create($Zrzut); $enc.Save($f); $f.Dispose()
    [IO.File]::WriteAllText("$Zrzut.txt", "$($ui.Zrob.Content)|$($ui.Zrob.IsEnabled)|$($ui.Stan.Text)")
    $win.Close()
})
[void]$win.ShowDialog()
