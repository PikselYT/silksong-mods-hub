# Okno instalatora modów. Zaznaczone mody są w grze, odznaczone nie: jeden przycisk instaluje, aktualizuje i usuwa.
param(
    [string]$GameDir = "", [string]$Katalog = "", [string]$Paczki = "",
    [string]$Zrzut = "", [string]$Zaznacz = "", [string]$Przelacz = "", [switch]$Kliknij   # testy: ustaw pola, kliknij, zapisz obraz okna i zamknij
)
. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "menedzer.ps1") -GameDir $GameDir -Katalog $Katalog -Paczki $Paczki -TylkoFunkcje
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="640" SizeToContent="Height" ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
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
    <DockPanel>
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Top" Margin="0,4,0,0">
        <RadioButton x:Name="Ang" Content="English" Foreground="#EFE8D6" FontSize="14" Cursor="Hand" VerticalContentAlignment="Center"/>
        <RadioButton x:Name="Pol" Content="Polski" Foreground="#EFE8D6" FontSize="14" Cursor="Hand" VerticalContentAlignment="Center" Margin="16,0,0,0"/>
      </StackPanel>
      <TextBlock x:Name="Tytul" FontFamily="Georgia" FontSize="30"/>
    </DockPanel>
    <TextBlock x:Name="Wstep" Foreground="#C3CFCB" Margin="0,6,0,18" TextWrapping="Wrap"/>
    <StackPanel x:Name="Lista"/>
    <DockPanel Margin="0,18,0,0">
      <Button x:Name="Zmien" DockPanel.Dock="Right" Padding="14,6" Margin="14,0,0,0"/>
      <TextBlock x:Name="Folder" Foreground="#C3CFCB" FontSize="13" TextWrapping="Wrap" VerticalAlignment="Center"/>
    </DockPanel>
    <Button x:Name="Zrob" Background="#EFE8D6" Foreground="#050D10" FontWeight="Bold" FontSize="17" Padding="20,12" Margin="0,18,0,0"/>
    <TextBlock x:Name="Stan" Margin="0,14,0,0" TextWrapping="Wrap" MinHeight="42" Foreground="#C3CFCB"/>
  </StackPanel>
</Window>
"@
$win = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$ui = @{}; foreach ($n in "Tytul", "Wstep", "Ang", "Pol", "Lista", "Zmien", "Folder", "Zrob", "Stan") { $ui[$n] = $win.FindName($n) }
$script:game = $null; $script:rows = @(); $script:busy = $false

function Refresh-Ui { $win.Dispatcher.Invoke([Action] { }, [Windows.Threading.DispatcherPriority]::Background) }
function Say([string]$t, [string]$color = "#C3CFCB") { $ui.Stan.Text = $t; $ui.Stan.Foreground = $color; Refresh-Ui }
function Count-Mods([int]$n) {
    if ($n -eq 1) { return "1 mod" }
    if (-not $Polski) { return "$n mods" }
    if (($n % 10) -in 2..4 -and ($n % 100) -notin 12..14) { return "$n mody" }
    return "$n modów"
}

function Set-Labels {
    $win.Title = $ui.Tytul.Text = T "Mody do Silksonga" "Silksong Mods"
    $ui.Wstep.Text = T "Zaznacz, co chcesz mieć w grze. Odznaczony mod zostanie usunięty." "Tick what you want in the game. Unticked mods are removed."
    $ui.Zmien.Content = T "Zmień folder" "Change folder"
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
    if ($p.Nowe.Count) { $t += (T "zainstaluj" "install") + " " + (Count-Mods $p.Nowe.Count) }
    if ($p.Aktualizacje.Count) { $t += (T "zaktualizuj" "update") + " " + (Count-Mods $p.Aktualizacje.Count) }
    if ($p.Usun.Count) { $t += (T "usuń" "remove") + " " + (Count-Mods $p.Usun.Count) }
    $s = $t -join ", "
    $ui.Zrob.Content = if ($s) { $s.Substring(0, 1).ToUpper() + $s.Substring(1) } else { (T "Nic do zmiany" "Nothing to change") }
    $ui.Zrob.IsEnabled = [bool]($s -and $script:game -and -not $script:busy)
}

# -Ponownie: te same dane w innym języku, bez pytania GitHuba i z zachowaniem zaznaczeń.
function Show-Mods([switch]$Ponownie) {
    $ui.Folder.Text = if ($script:game) { (T "Gra: $script:game" "Game: $script:game") } else { (T "Nie widzę gry. Wskaż folder z plikiem $($Mod.gra.exe).exe." "Game not found. Choose the folder with $($Mod.gra.exe).exe.") }
    $before = @{}
    if ($Ponownie) { foreach ($r in $script:rows) { $before[$r.M.id] = $r } }
    $problem = $null
    $script:rows = @(foreach ($m in Get-Mods) {
        if ($before[$m.id]) { $before[$m.id]; continue }
        $have = if ($script:game) { Get-InstalledVersion $script:game $m }
        $rel = $null
        if (-not $problem) { try { $rel = Get-Release $m } catch { $problem = $_.Exception.Message } }
        [pscustomobject]@{ M = $m; Jest = $have; Wydanie = $rel; Box = $null }
    })
    $ui.Lista.Children.Clear()
    foreach ($r in $script:rows) {
        $box = New-Object Windows.Controls.CheckBox
        $box.IsChecked = if ($before[$r.M.id]) { $r.Box.IsChecked } else { [bool]$r.Jest }
        $box.IsEnabled = [bool]($r.Jest -or $r.Wydanie)
        $box.Foreground = "#EFE8D6"; $box.VerticalContentAlignment = "Top"; $box.Padding = "12,0,0,0"; $box.Cursor = "Hand"
        [Windows.Automation.AutomationProperties]::SetName($box, (Get-Text $r.M nazwa))
        $text = New-Object Windows.Controls.StackPanel; $text.Margin = "0,-5,0,0"
        $state = if ($r.Jest -and $r.Wydanie -and $r.Wydanie.Wersja -gt $r.Jest) { (T "Masz $($r.Jest), jest nowsza wersja $($r.Wydanie.Wersja)" "You have $($r.Jest), version $($r.Wydanie.Wersja) is available") }
            elseif ($r.Jest) { (T "W grze, wersja $($r.Jest)" "Installed, version $($r.Jest)") }
            elseif ($r.Wydanie) { (T "Wersja $($r.Wydanie.Wersja)" "Version $($r.Wydanie.Wersja)") }
            elseif ($problem) { (T "Nie udało się sprawdzić wydania" "Could not check for a release") }
            else { (T "Jeszcze bez publicznego wydania" "No public release yet") }
        foreach ($l in @((Get-Text $r.M nazwa), 19, "#EFE8D6"), @((Get-Text $r.M skrot), 14, "#C3CFCB"), @($state, 13, "#D8B25A")) {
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
    $d.Description = (T "Wskaż folder gry (ten z plikiem $($Mod.gra.exe).exe)" "Choose the game folder (the one with $($Mod.gra.exe).exe)")
    if ($d.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { return }
    if (-not (Test-GameDir $d.SelectedPath)) { Say (T "W tym folderze nie ma gry $($Mod.gra.nazwa)." "$($Mod.gra.nazwa) is not in this folder.") "#E89A7A"; return }
    $script:game = $d.SelectedPath
    Say ""; Show-Mods
})

function Set-Language([bool]$pl) {
    if ($script:busy -or $pl -eq $Polski) { return }
    $script:Polski = $pl
    Say ""; Set-Labels
    if ($script:rows.Count) { Show-Mods -Ponownie }
}
$ui.Ang.IsChecked = -not $Polski; $ui.Pol.IsChecked = [bool]$Polski
$ui.Ang.Add_Checked({ Set-Language $false }); $ui.Pol.Add_Checked({ Set-Language $true })
Set-Labels

$apply = {
    $p = Get-Plan
    $script:busy = $true
    Update-Button; $ui.Zmien.IsEnabled = $ui.Lista.IsEnabled = $ui.Ang.IsEnabled = $ui.Pol.IsEnabled = $false
    $say = { param($t) Say $t }
    $done = $null
    try {
        $in = @($p.Nowe + $p.Aktualizacje | ForEach-Object { $_.M })
        if ($in.Count) { Install-Mods $script:game $in $say }
        if ($p.Usun.Count) { Remove-Mods $script:game @($p.Usun | ForEach-Object { $_.M }) $say }
        $done = if ($in.Count) { (T "Gotowe. Uruchom grę: ustawienia modów są w zakładce Mody w menu." "Done. Start the game: mod settings are in the Mods tab of the menu.") } else { (T "Gotowe. Usunięte razem z ustawieniami." "Done. Removed together with their settings.") }
    } catch { $wrong = $_.Exception.Message }
    $script:busy = $false; $ui.Zmien.IsEnabled = $ui.Lista.IsEnabled = $ui.Ang.IsEnabled = $ui.Pol.IsEnabled = $true
    Show-Mods
    if ($done) { Say $done "#8FD3B0" } else { Say $wrong "#E89A7A" }
}
$ui.Zrob.Add_Click($apply)

$win.Add_ContentRendered({
    try {
        $ui.Ang.IsEnabled = $ui.Pol.IsEnabled = $false
        Say (T "Sprawdzam mody..." "Checking mods...")
        $checking = $ui.Stan.Text
        $script:Mod = Get-Catalog
        $script:game = try { Find-GameDir } catch { $null }
        Show-Mods
        if ($ui.Stan.Text -eq $checking) { Say "" }
    } catch { Say $_.Exception.Message "#E89A7A" }
    $ui.Ang.IsEnabled = $ui.Pol.IsEnabled = $true
    if (-not $Zrzut) { return }
    if ($Zaznacz) { foreach ($r in $script:rows) { $r.Box.IsChecked = ($Zaznacz -split ',') -contains $r.M.folder } ; Update-Button }
    if ($Przelacz) { $(if ($Przelacz -eq "pl") { $ui.Pol } else { $ui.Ang }).IsChecked = $true }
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
