#requires -Version 5.1
<#
  Abaqus/CAE 多版本通用保存设置。无参数打开中文界面。
  .\AbaqusSave.ps1 -Action Show
  .\AbaqusSave.ps1 -Action Apply -WorkDir 'D:\abaqus day' -SaveDir 'D:\abaqus component' -Extensions 'cae inp mst sta odb' -Mode Move
  .\AbaqusSave.ps1 -Action Apply -Mode Copy
  .\AbaqusSave.ps1 -Action Defaults
  首次应用会生成独立的图形启动程序。之后只需修改 JSON 配置并同步桌面快捷方式。
#>
[CmdletBinding()]
param(
    [ValidateSet('Settings','Show','Apply','Defaults','Install','List','Launch')]
    [string]$Action='Settings',
    [string]$Launcher, [string]$WorkDir, [string]$SaveDir, [string]$Extensions,
    [ValidateSet('Move','Copy','Off')][string]$Mode
)
$ErrorActionPreference='Stop'
$bin=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AbaqusSave'
$desktop=[Environment]::GetFolderPath('DesktopDirectory')
$app=Join-Path $bin 'AbaqusSave.exe'
$config=Join-Path $bin 'AbaqusSave.json'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if(!(Test-Path -LiteralPath $compiler)){$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'}
function Find-AbaqusCommands {
    $dirs=@($env:Path -split ';')
    $roots=@()
    foreach($disk in [IO.DriveInfo]::GetDrives()){
        if($disk.DriveType -ne 'Fixed' -or !$disk.IsReady){continue}
        foreach($suffix in 'SIMULIA','Program Files\SIMULIA','Program Files\Dassault Systemes\SIMULIA','Abaqus'){
            $root=Join-Path $disk.RootDirectory.FullName $suffix
            if([IO.Directory]::Exists($root)){$roots+=$root; $dirs+=Join-Path $root 'Commands'}
        }
    }
    $found=@()
    foreach($d in ($dirs | Sort-Object -Unique)){
        $d=$d.Trim('"',' ')
        if($d -notmatch '^[a-zA-Z]:\\' -or ![IO.Directory]::Exists($d)){continue}
        $found+=@(Get-ChildItem -LiteralPath $d -Filter 'ab*' -File -ErrorAction SilentlyContinue |
            Where-Object Name -Match '^(abaqus|abq[0-9][a-z0-9_.-]*)\.(bat|cmd)$' | ForEach-Object FullName)
    }
    foreach($root in $roots){
        foreach($pattern in 'EstProducts\*\win_b64\code\bin\SMALauncher.exe','*\win_b64\code\bin\SMALauncher.exe'){
            foreach($file in @(Get-ChildItem -Path (Join-Path $root $pattern) -File -ErrorAction SilentlyContinue)){
                $ver=$file.Directory.Parent.Parent.Parent.Name
                if(!($found | Where-Object {[IO.Path]::GetFileNameWithoutExtension($_) -eq ('abq'+$ver)})){$found+=$file.FullName}
            }
        }
    }
    @($found | Sort-Object -Unique | Sort-Object @{Expression={if([IO.Path]::GetFileName($_) -match '^abq\d'){0}else{1}}},@{Expression={[IO.Path]::GetFileName($_)};Descending=$true})
}
function Get-LaunchLabel([string]$file){
    $name=[IO.Path]::GetFileNameWithoutExtension($file)
    if($name -match '^abq([0-9][a-z0-9_.-]*)$'){return "Abaqus CAE $($Matches[1])"}
    if($file -match '\\([0-9][a-z0-9_.-]*)\\win_b64\\code\\bin\\SMALauncher.exe$'){return "Abaqus CAE $($Matches[1])"}
    return 'Abaqus CAE'
}
function Get-VersionIcon([string]$file){
    if(!$file){return}
    $folder=[IO.Path]::GetDirectoryName($file)
    $version=(Get-LaunchLabel $file) -replace '^Abaqus CAE ?',''
    if(!$version){return}
    foreach($rel in @("..\EstProducts\$version\win_b64\resources\install\cae\abq.ico","..\$version\win_b64\resources\install\cae\abq.ico","..\..\resources\install\cae\abq.ico")){
        $candidate=[IO.Path]::GetFullPath((Join-Path $folder $rel))
        if([IO.File]::Exists($candidate)){return $candidate}
    }
}
$choices=@(Find-AbaqusCommands)
if($Action -eq 'List'){ $choices; return }
function Get-AbaqusDefaults {
    $root=if([IO.Directory]::Exists('D:\')){'D:\'}else{[Environment]::GetFolderPath('MyDocuments')}
    [pscustomobject]@{Launcher=$choices[0]; WorkDir=(Join-Path $root 'abaqus day'); SaveDir=(Join-Path $root 'abaqus component'); Extensions=@('.cae','.inp','.mst','.sta','.odb'); Mode='Move'}
}
function Get-AbaqusOptions {
    if(Test-Path -LiteralPath $config){return ([IO.File]::ReadAllText($config) | ConvertFrom-Json)}
    $settings=Get-AbaqusDefaults
    foreach($choice in $choices){
        if([IO.Path]::GetFileName($choice) -ne 'abq2022.bat'){continue}
        $old=Join-Path ([IO.Path]::GetDirectoryName($choice)) 'AbaqusSave2022.json'
        if([IO.File]::Exists($old)){
            $settings=([IO.File]::ReadAllText($old) | ConvertFrom-Json)
            $settings | Add-Member -MemberType NoteProperty -Name Launcher -Value $choice -Force
            break
        }
    }
    return $settings
}
function ConvertTo-AbaqusOptions([string]$work,[string]$save,[string]$types,[string]$policy,[string]$command) {
    $command=$command.Trim().Trim('"')
    if(![IO.File]::Exists($command) -or $command -notmatch '^[A-Za-z]:\\' -or $command -notmatch '(\.bat|\.cmd|\\SMALauncher\.exe|\\abaqus\.exe)$'){
        throw '请从列表选择版本，或浏览到 Abaqus 安装目录的启动命令文件。'
    }
    if([IO.Path]::GetFileName($command) -eq '修改保存设置.cmd'){throw '请选择用于启动 Abaqus 的命令文件。'}
    $paths=foreach($text in @($work,$save)) {
        $path=$text.Trim().Trim('"').Replace('/','\')
        if($path -notmatch '^[a-zA-Z]:\\' -or $path.Substring(2) -match '[:*?"<>|]'){
            throw '请填写完整的本地文件夹路径，例如 D:\abaqus day。'
        }
        $path=[IO.Path]::GetFullPath($path).TrimEnd('\')
        if($path.Length -lt 4){throw '请选择专用工作文件夹，不能直接选磁盘根目录。'}
        $path
    }
    if($paths[0] -eq $paths[1]){throw '工作目录和保存目录不能相同。'}
    $items=@()
    foreach($item in ($types -split '[\s,，、;；]+')){
        if(!$item){continue}
        $ext='.'+$item.TrimStart('.').ToLowerInvariant()
        if($ext -notmatch '^\.[a-z0-9]{1,24}$' -or $ext -eq '.lck'){throw "请检查文件类型 $item。不要包含通配符或锁文件。"}
        if($items -notcontains $ext){$items+=$ext}
    }
    if(!$items.Count -and $policy -ne 'Off'){throw '请至少填一种文件类型。'}
    $policyName=@('Move','Copy','Off') | Where-Object {$_ -eq $policy}
    if(!$policyName){throw '请选择有效的整理方式。'}
    [pscustomobject]@{Launcher=$command;WorkDir=$paths[0];SaveDir=$paths[1];Extensions=$items;Mode=$policyName}
}
function Initialize-AbaqusLauncher {
    if(Test-Path -LiteralPath $app -PathType Leaf){return}
    [void][IO.Directory]::CreateDirectory($bin)
    $dir=Join-Path $bin ('BuildSave-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($dir)
    try {
        $one=Join-Path $dir 'DayFiles.cs'
        $two=Join-Path $dir 'Launcher.cs'
        $exe=Join-Path $dir 'AbaqusSave.exe'
        [IO.File]::WriteAllText($one,(Get-ArchiveSource),[Text.Encoding]::UTF8)
        [IO.File]::WriteAllText($two,(Get-LauncherSource),[Text.Encoding]::UTF8)
        $result=& $compiler /nologo /target:winexe /optimize+ /codepage:65001 /reference:System.Windows.Forms.dll /reference:System.Management.dll /reference:System.Web.Extensions.dll  "/out:$exe" $one $two 2>&1
        if($LASTEXITCODE -ne 0){throw ($result -join [Environment]::NewLine)}
        [IO.File]::Move($exe,$app)
    } finally {
        foreach($leaf in 'DayFiles.cs','Launcher.cs','AbaqusSave.exe'){[IO.File]::Delete((Join-Path $dir $leaf))}
        [IO.Directory]::Delete($dir,$false)
    }
}
function Save-AbaqusOptions($options) {
    Initialize-AbaqusLauncher
    $key=[guid]::NewGuid().ToString('N')
    $stage=Join-Path $bin ("config-$key.tmp")
    $errorFile=Join-Path $bin ("check-$key.tmp")
    $rollback=Join-Path $bin ("previous-$key.tmp")
    $haveOld=Test-Path -LiteralPath $config
    $mutex=New-Object System.Threading.Mutex($false,'Local\AbaqusSaveOptions')
    try { $held=$mutex.WaitOne(5000) } catch [Threading.AbandonedMutexException] { $held=$true }
    if(!$held){$mutex.Dispose();throw '另一个窗口正在保存设置，请稍后再试。'}
    try {
        [IO.File]::WriteAllText($stage,($options | ConvertTo-Json -Depth 4),[Text.Encoding]::UTF8)
        $verify=Start-Process -FilePath $app -WindowStyle Hidden -ArgumentList ('--validate "'+$stage+'" "'+$errorFile+'"') -Wait -PassThru
        if($verify.ExitCode -ne 0){
            if(Test-Path -LiteralPath $errorFile){throw ([IO.File]::ReadAllText($errorFile))}
            throw '无法验证设置，原设置保持不变。'
        }
        $shell=New-Object -ComObject WScript.Shell
        $targetPath=Join-Path $desktop ((Get-LaunchLabel $options.Launcher)+'.lnk')
        $previousPath=$null
        foreach($item in @(Get-ChildItem -LiteralPath $desktop -Filter 'Abaqus CAE*.lnk' -File)){
            $prior=$shell.CreateShortcut($item.FullName)
            if($prior.TargetPath -eq $app){$previousPath=$item.FullName; break}
            if($prior.TargetPath -eq 'D:\SIMULIA\Commands\AbaqusSave2022.exe' -and $item.Name -eq 'Abaqus CAE 2022.lnk'){$previousPath=$item.FullName}
        }
        if([IO.File]::Exists($targetPath) -and $targetPath -ne $previousPath){
            $targetPath=Join-Path $desktop 'Abaqus CAE - 通用.lnk'
            if([IO.File]::Exists($targetPath) -and $targetPath -ne $previousPath){throw '桌面已有同名快捷方式，请检查其目标。'}
        }
        $hadLink=[bool]$previousPath
        $linkPath=if($hadLink){$previousPath}else{$targetPath}
        $link=$shell.CreateShortcut($linkPath)
        if($hadLink){
            $oldBytes=[IO.File]::ReadAllBytes($linkPath)
            $original=Join-Path $bin 'original.lnk.bak'
            if(!(Test-Path -LiteralPath $original)){[IO.File]::WriteAllBytes($original,$oldBytes)}
        }
        if($haveOld){[IO.File]::Replace($stage,$config,$rollback)}
        else{[IO.File]::Move($stage,$config)}
        try {
            $link.TargetPath=$app
            $link.WorkingDirectory=$options.WorkDir
            $newIcon=Get-VersionIcon $options.Launcher
            $link.IconLocation=if($newIcon){$newIcon+',0'}else{$app+',0'}
            $link.Description='Abaqus CAE  ·  '+[IO.Path]::GetFileName($options.Launcher)+'  ·  退出后按保存设置整理文件'
            $link.Save()
            $saved=$shell.CreateShortcut($linkPath)
            if($saved.WorkingDirectory -ne $options.WorkDir -or $saved.TargetPath -ne $app){
                throw '桌面快捷方式更新失败。'
            }
            if($targetPath -ne $linkPath){[IO.File]::Move($linkPath,$targetPath)}
        } catch {
            if($haveOld){[IO.File]::Copy($rollback,$config,$true)}else{[IO.File]::Delete($config)}
            if($hadLink){[IO.File]::WriteAllBytes($linkPath,$oldBytes)}
            throw
        }
        if($haveOld){
            [IO.File]::Copy($rollback,$config+'.bak',$true)
            [IO.File]::Delete($rollback)
        }
    } finally {
        $mutex.ReleaseMutex()
        $mutex.Dispose()
        [IO.File]::Delete($stage)
        [IO.File]::Delete($errorFile)
    }
}

function Get-ArchiveSource {
@'
using System;
using System.IO;
using System.Threading;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
using System.Collections.Generic;
using System.Windows.Forms;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal sealed class SaveOptions
{
    public string Launcher {get;set;}
    public string WorkDir {get;set;}
    public string SaveDir {get;set;}
    public string[] Extensions {get;set;}
    public string Mode {get;set;}
    public SaveOptions() {}
}

internal static class DayFiles
{
    internal static string Day,Component,Mode,Command;
    static readonly HashSet<string> Extensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    static string FolderPath(string value)
    {
        if(string.IsNullOrWhiteSpace(value) || !Regex.IsMatch(value,@"^[A-Za-z]:\\") ||
           value.Substring(2).Contains(":") || value.IndexOfAny(new char[]{'*','?','"','|','<','>'})>=0)
            throw new IOException("请填写完整的本地文件夹路径。");
        string full=Path.GetFullPath(value).TrimEnd('\\');
        if(full.Length<4) throw new IOException("请选择专用文件夹，不能使用盘符根目录。");
        foreach(string part in full.Split('\\'))
            if(part.EndsWith(" ")||part.EndsWith(".")) throw new IOException("目录名不能以空格或句点结尾。");
        return full;
    }
    internal static void Load(string file)
    {
        SaveOptions options=new JavaScriptSerializer().Deserialize<SaveOptions>(File.ReadAllText(file));
        if(options==null) throw new IOException("设置文件为空。");
        Command=options.Launcher;
        Day=FolderPath(options.WorkDir);
        Component=FolderPath(options.SaveDir);
        if(String.Equals(Day,Component,StringComparison.OrdinalIgnoreCase))
            throw new IOException("工作目录和保存目录必须不同。");
        Mode=options.Mode;
        if(Mode!="Move" && Mode!="Copy" && Mode!="Off") throw new IOException("整理方式无效。");
        Extensions.Clear();
        if(options.Extensions!=null) foreach(string ext in options.Extensions)
        {
            if(!Regex.IsMatch(ext,@"^\.[A-Za-z0-9]{1,24}$") ||
                String.Equals(ext,".lck",StringComparison.OrdinalIgnoreCase))
                throw new IOException("不支持的扩展名 " + ext);
            Extensions.Add(ext);
        }
        if(Extensions.Count==0 && Mode!="Off") throw new IOException("请选择文件类型。");
        CheckFolder(Day);
        if(Mode!="Off") CheckFolder(Component);
    }

    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern SafeFileHandle CreateFile(string name,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
    [DllImport("kernel32.dll",SetLastError=true)]
    static extern bool SetFileInformationByHandle(SafeFileHandle handle,int type,ref int data,uint size);

    static void CheckFolder(string folder)
    {
        for(DirectoryInfo d=new DirectoryInfo(folder);d!=null;d=d.Parent)
            if(d.Exists && (d.Attributes & FileAttributes.ReparsePoint)!=0)
                throw new IOException("请使用实际目录，避开链接 " + d.FullName);
        Directory.CreateDirectory(folder);
    }
    static string Digest(Stream input)
    {
        input.Position=0;
        using (SHA256 sha=SHA256.Create()) return Convert.ToBase64String(sha.ComputeHash(input));
    }
    static void CheckFile(string path)
    {
        if ((File.GetAttributes(path) & (FileAttributes.Directory | FileAttributes.ReparsePoint | FileAttributes.ReadOnly))!=0)
            throw new IOException("文件受保护 " + path);
    }
    static void SaveOne(string source,string destination)
    {
        CheckFile(source);
        string target=Path.Combine(destination,Path.GetFileName(source));
        DateTime sourceTime=File.GetLastWriteTimeUtc(source);
        // Lock the exact source through verification and removal. Never delete a replacement by name.
        using (SafeFileHandle handle=CreateFile(source,Mode=="Move"?0x80010000u:0x80000000u,0,IntPtr.Zero,3,0,IntPtr.Zero))
        {
            if(handle.IsInvalid) throw new IOException("文件正在使用或无法访问 " + source);
            using (FileStream input=new FileStream(handle,FileAccess.Read))
            {
                string expected=null;
                string final=target;
                bool exists=File.Exists(target);
                bool identical=false;
                if(exists)
                {
                    CheckFile(target);
                    expected=Digest(input);
                    using(FileStream old=File.Open(target,FileMode.Open,FileAccess.Read,FileShare.None))
                        identical=(old.Length==input.Length && Digest(old)==expected);
                }
                if(!identical)
                {
                    string backup=null;
                    if(exists)
                    {
                        string history=Path.Combine(destination,"历史版本");
                        CheckFolder(history);
                        string version=Path.Combine(history,DateTime.Now.ToString("yyyyMMdd-HHmmss-fff")+"-"+Guid.NewGuid().ToString("N").Substring(0,8));
                        CheckFolder(version);
                        string alternate=Path.Combine(version,Path.GetFileName(source));
                        if(File.GetLastWriteTimeUtc(target)>sourceTime || input.Length==0)
                            final=alternate;
                        else
                            backup=alternate;
                    }
                    string temp=Path.Combine(destination,".cae-transfer-"+Guid.NewGuid().ToString("N")+".tmp");
                    try
                    {
                        using(FileStream output=File.Open(temp,FileMode.CreateNew,FileAccess.ReadWrite,FileShare.None))
                        {
                            input.Position=0;
                            using(SHA256 sha=SHA256.Create())
                            {
                                byte[] buffer=new byte[1024*1024];
                                int n;
                                while((n=input.Read(buffer,0,buffer.Length))>0)
                                {
                                    output.Write(buffer,0,n);
                                    sha.TransformBlock(buffer,0,n,buffer,0);
                                }
                                sha.TransformFinalBlock(buffer,0,0);
                                expected=Convert.ToBase64String(sha.Hash);
                            }
                            output.Flush(true);
                            if(output.Length!=input.Length)
                                throw new IOException("复制校验失败 " + source);
                        }
                        File.SetLastWriteTimeUtc(temp,sourceTime);
                        if(backup!=null) File.Replace(temp,final,backup);
                        else File.Move(temp,final);
                    }
                    finally { if(File.Exists(temp)) File.Delete(temp); }
                }
                using(FileStream result=File.Open(final,FileMode.Open,FileAccess.Read,FileShare.Read))
                {
                    if(result.Length!=input.Length || Digest(result)!=expected)
                        throw new IOException("目标文件校验失败 " + final);
                    if(Mode!="Move") return;
                    int dispose=1;
                    if(!SetFileInformationByHandle(handle,4,ref dispose,4))
                        throw new IOException("已复制，工作副本暂时无法移除 " + source);
                }
            }
        }
    }
    internal static List<string> Transfer(string day,string destination)
    {
        List<string> pending=new List<string>();
        if(Mode=="Off") return pending;
        if(Mode!="Copy" && Mode!="Move") throw new IOException("设置未加载。");
        CheckFolder(day);
        CheckFolder(destination);
        foreach(string file in Directory.GetFiles(day))
        {
            if(!Extensions.Contains(Path.GetExtension(file))) continue;
            try
            {
                if(File.Exists(Path.ChangeExtension(file,".lck"))) throw new IOException("存在作业锁 " + file);
                SaveOne(file,destination);
            }
            catch(Exception e){pending.Add(e.Message);}
        }
        return pending;
    }
    static bool Running(params string[] names)
    {
        foreach(string name in names)
        {
            Process[] ps=Process.GetProcessesByName(name);
            foreach(Process p in ps) p.Dispose();
            if(ps.Length>0) return true;
        }
        return false;
    }
    internal static void AfterSession(Process launcher)
    {
        if(Mode=="Off") return;
        launcher.WaitForExit();
        Thread.Sleep(1250);
        while(Running("ABQcaeK","ABQcaeG","standard","explicit","explicit_dp","pre","ABQjob","ABQLauncher","ABQcaeS","ABQstd","ABQexp","ABQexp_dp"))
            Thread.Sleep(4000);
        using(Mutex guard=new Mutex(false,@"Local\AbaqusDayTransfer2022"))
        {
            try { guard.WaitOne(); }
            catch(AbandonedMutexException) {}
            try
            {
                for(int i=0;i<3;i++)
                {
                    if(Running("ABQcaeK","ABQcaeG","standard","explicit","explicit_dp","pre")) return;
                    List<string> pending=Transfer(Day,Component);
                    if(pending.Count==0) return;
                    if(i<2) Thread.Sleep(3000);
                    else MessageBox.Show("以下文件已保留在工作目录，下次关闭时将重试。\r\n"+String.Join("\r\n",pending.ToArray()),"Abaqus CAE");
                }
            }
            finally { guard.ReleaseMutex(); }
        }
    }
}


'@
}

function Get-LauncherSource {
@'
using System;
using System.Diagnostics;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

internal static class CaeMaxView
{
    static string Cmd, Native;
    static bool Batch, Special2022;
    static void Configure(string command) {
        if(String.IsNullOrWhiteSpace(command) || !Path.IsPathRooted(command) ||
           !File.Exists(command) || command.Contains("%"))
            throw new IOException("找不到有效的 Abaqus 启动命令，请打开保存设置重新选择版本。");
        Cmd=Path.GetFullPath(command);
        Batch=System.Text.RegularExpressions.Regex.IsMatch(Cmd,@"(?i)\.(bat|cmd)$");
        Native=Cmd;
        if(!Batch && !System.Text.RegularExpressions.Regex.IsMatch(Path.GetFileName(Cmd),@"(?i)^(SMALauncher|abaqus)\.exe$"))
            throw new IOException("请选择 Abaqus 命令文件或 SMALauncher.exe。");
        Special2022=false;
        if(Path.GetFileName(Cmd).Equals("abq2022.bat",StringComparison.OrdinalIgnoreCase)){
            string dir=Path.GetDirectoryName(Cmd);
            string native=Path.GetFullPath(Path.Combine(dir,@"..\EstProducts\2022\win_b64\code\bin\SMALauncher.exe"));
            if(File.Exists(native) && File.Exists(Path.Combine(dir,"AbaqusToolbar2022.py")) &&
               File.ReadAllText(Cmd).IndexOf(native,StringComparison.OrdinalIgnoreCase)>=0){
                Native=native;
                Batch=false;
                Special2022=true;
            }
        }
    }
    delegate bool Visit(IntPtr h,IntPtr data);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr mode);
    [DllImport("user32.dll")] static extern bool EnumWindows(Visit action,IntPtr data);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint id);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h,StringBuilder text,int count);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr hwnd, int show);
    static uint Owner(IntPtr hwnd) {uint p; GetWindowThreadProcessId(hwnd,out p);return p;}
    static int Parent(int pid) {
        using(var item=new ManagementObject("Win32_Process.Handle='"+pid+"'"))
            return Convert.ToInt32(item["ParentProcessId"]);
    }
    static int FindOurGui(int root) {
        foreach(var proc in Process.GetProcessesByName("ABQcaeG")) using(proc) {
            try {
                int parent=Parent(proc.Id);
                for(int i=0;i<6 && parent>0;i++){
                    if(parent==root)return proc.Id;
                    parent=Parent(parent);
                }
            }catch(Exception){}
        }
        return 0;
    }
    static IntPtr FindMain(int id) {
        IntPtr main=IntPtr.Zero;
        EnumWindows(delegate(IntPtr w,IntPtr arg){
            if(Owner(w)!=(uint)id || !IsWindowVisible(w))return true;
            var text=new StringBuilder(240);GetWindowText(w,text,text.Capacity);
            if(!text.ToString().StartsWith("Abaqus/CAE",StringComparison.OrdinalIgnoreCase))return true;
            main=w;return false;
        },IntPtr.Zero);
        return main;
    }
    static void RestoreTopRow() {
        if(!Special2022)return;
        var dir=Path.GetDirectoryName(Cmd);
        var helper=Path.Combine(dir,"AbaqusToolbar2022.py");
        if(!File.Exists(helper))return;
        try {
            var start=new ProcessStartInfo(Native);
            start.UseShellExecute=false;start.CreateNoWindow=true;
            start.WorkingDirectory=dir;
            start.EnvironmentVariables["ABA_COMMAND"]="abq2022.bat";
            start.EnvironmentVariables["ABA_COMMAND_FULL"]=Cmd;
            start.Arguments="python \""+helper+"\"";
            using(Process prefs=Process.Start(start)) {
                prefs.WaitForExit(15000);
            }
        } catch(Exception) { /* Leave CAE usable if the optional layout helper is absent. */ }
    }
    [STAThread] static int Main(string[] args) {
        if(args.Length==3 && args[0]=="--validate"){
            try { DayFiles.Load(args[1]); Configure(DayFiles.Command); return 0; }
            catch(Exception ex){File.WriteAllText(args[2],ex.Message);return 2;}
        }
        try{
            DayFiles.Load(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"AbaqusSave.json"));
            if(args.Length>=2 && args[0]=="--launcher"){
                Configure(args[1]);
                args=new System.Collections.Generic.List<string>(args).GetRange(2,args.Length-2).ToArray();
            }else Configure(DayFiles.Command);
            try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch(EntryPointNotFoundException) {}
            var launch=new ProcessStartInfo(Batch ? Path.Combine(Environment.SystemDirectory,"cmd.exe") : Native);
            launch.UseShellExecute=false;launch.CreateNoWindow=true;
            launch.WorkingDirectory=DayFiles.Day;
            launch.Arguments="cae";
            if(!Batch){
                launch.EnvironmentVariables["ABA_COMMAND"]=Special2022 ? Path.GetFileName(Cmd) : "abaqus.bat";
                launch.EnvironmentVariables["ABA_COMMAND_FULL"]=Cmd;
            }
            // Default to native OpenGL. The optional flag affects this session only.
            if(args.Length>0 && String.Equals(args[0],"--software",StringComparison.OrdinalIgnoreCase)){
                launch.EnvironmentVariables.Remove("CAE_780M_FAST_VIEW");
                launch.EnvironmentVariables["ABAQUS_NO_HARDWARE_ACCELERATION"]="1";
                args=Array.FindAll(args,arg=>!String.Equals(arg,"--software",StringComparison.OrdinalIgnoreCase));
            }else if(Special2022){
                launch.EnvironmentVariables.Remove("ABAQUS_NO_HARDWARE_ACCELERATION");
                launch.EnvironmentVariables["CAE_780M_FAST_VIEW"]="1";
            }
            if(args.Length==1 && File.Exists(args[0]) && String.Equals(Path.GetExtension(args[0]),".cae",StringComparison.OrdinalIgnoreCase)){
                if(Batch && Path.GetFullPath(args[0]).Contains("%")) throw new IOException("请从 CAE 内打开路径含百分号的模型。");
                launch.Arguments="cae database=\""+Path.GetFullPath(args[0])+"\"";
            }
            if(Batch)launch.Arguments="/d /v:off /s /c \"\""+Cmd+"\" "+launch.Arguments+"\"";
            RestoreTopRow();
            using(Process root=Process.Start(launch)){
                int gui=0;IntPtr h=IntPtr.Zero;
                var timer=Stopwatch.StartNew();
                while(timer.Elapsed.TotalSeconds<120 && !root.WaitForExit(480)){
                    if(gui==0)gui=FindOurGui(root.Id);
                    if(gui!=0)h=FindMain(gui);
                    if(h!=IntPtr.Zero)break;
                }
                if(h!=IntPtr.Zero && Owner(h)==(uint)gui){
                    if(!IsZoomed(h) && !IsIconic(h))ShowWindowAsync(h,3);
                    DayFiles.AfterSession(root);
                    return 0;
                }
                if(!root.HasExited) DayFiles.AfterSession(root);
                if(root.HasExited && root.ExitCode!=0){
                    MessageBox.Show("Abaqus/CAE 未能启动，请检查 Abaqus 安装、许可证及工作目录。","Abaqus CAE");
                    return root.ExitCode;
                }
                return 0;
            }
        }catch(Exception e){
            MessageBox.Show(e.Message,"Abaqus CAE");return 1;
        }
    }
}

'@
}
function Show-AbaqusSettings($options){
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $form=New-Object Windows.Forms.Form
    $form.Text='Abaqus CAE  ·  通用保存设置'
    $form.StartPosition='CenterScreen'
    $form.FormBorderStyle='FixedDialog'
    $form.MaximizeBox=$false
    $form.MinimizeBox=$false
    $form.BackColor=[Drawing.Color]::White
    if($icon -and (Test-Path -LiteralPath $icon)){$form.Icon=New-Object Drawing.Icon($icon)}
    $form.AutoScaleMode='None'
    $display=$form.CreateGraphics()
    $factor=[Math]::Min($display.DpiX/96.0,([Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height-90)/608.0)
    $display.Dispose()
    $form.ClientSize=New-Object Drawing.Size([int](682*$factor),[int](608*$factor))
    function New-SettingsControl($kind,$text,$left,$top,$width,$height,$size=14,$color='#203449',$bold=$false){
        $widget=New-Object ('Windows.Forms.'+$kind)
        $widget.SetBounds([int]($left*$factor),[int]($top*$factor),[int]($width*$factor),[int]($height*$factor))
        $style=if($bold){[Drawing.FontStyle]::Bold}else{[Drawing.FontStyle]::Regular}
        $widget.Font=[Drawing.Font]::new('Microsoft YaHei UI',[single]($size*$factor),$style,[Drawing.GraphicsUnit]::Pixel)
        $widget.ForeColor=[Drawing.ColorTranslator]::FromHtml($color)
        $widget.Text=$text
        if($kind -eq 'Button'){
            $widget.FlatStyle='Flat'
            $widget.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#D0DBE5')
            $widget.BackColor=[Drawing.ColorTranslator]::FromHtml('#F4F7FA')
            $widget.Cursor=[Windows.Forms.Cursors]::Hand
        }
        $form.Controls.Add($widget)
        return $widget
    }
    [void](New-SettingsControl Label 'Abaqus 多版本保存设置' 26 18 610 34 23 '#17324D' $true)
    [void](New-SettingsControl Label '以下版本共用保存规则。选中的版本用于桌面快捷方式，下次启动时生效。' 28 58 638 26 13 '#50647A')
    [void](New-SettingsControl Label '启动版本' 28 101 90 26 14 '#203449' $true)
    $cmdBox=New-SettingsControl ComboBox '' 126 98 434 32 14
    $cmdBox.DropDownWidth=[int](535*$factor)
    foreach($command in $choices){[void]$cmdBox.Items.Add($command)}
    $pickCmd=New-SettingsControl Button '浏览…' 573 95 81 33
    [void](New-SettingsControl Label '列表未显示时，选择安装目录下的 abq版本号.bat 或 abaqus.bat。' 126 131 535 24 13 '#50647A')
    [void](New-SettingsControl Label '工作目录' 28 164 90 26 14 '#203449' $true)
    $workBox=New-SettingsControl TextBox '' 126 161 434 30 15
    $pickWork=New-SettingsControl Button '浏览…' 573 158 81 33
    [void](New-SettingsControl Label '保存目录' 28 215 90 26 14 '#203449' $true)
    $saveBox=New-SettingsControl TextBox '' 126 212 434 30 15
    $pickSave=New-SettingsControl Button '浏览…' 573 209 81 33
    [void](New-SettingsControl Label '文件类型' 28 266 90 26 14 '#203449' $true)
    $typesBox=New-SettingsControl TextBox '' 126 263 528 32 15
    [void](New-SettingsControl Label '扩展名用空格或逗号分隔。只处理工作目录第一层的匹配文件，包括已有文件。' 126 295 535 42 13 '#50647A')
    [void](New-SettingsControl Label '整理方式' 28 339 90 27 14 '#203449' $true)
    $modeList=New-SettingsControl ComboBox '' 126 335 528 34 15
    $modeList.DropDownStyle='DropDownList'
    [void]$modeList.Items.AddRange([object[]]@('移动　校验成功后删除工作目录中的对应文件','复制　两个目录都保留文件','暂停　只设置工作目录，不自动整理文件'))
    $note=New-SettingsControl Label '' 28 389 626 110 14 '#244760'
    $note.BackColor=[Drawing.ColorTranslator]::FromHtml('#EFF5FA')
    $note.Padding=[Windows.Forms.Padding]::new([int](14*$factor),[int](12*$factor),[int](12*$factor),[int](10*$factor))
    $note.Text=@('退出 CAE 且本机计算结束后开始整理。正在使用的文件会留在原处。','同名文件以较新的版本为准，另一版存入保存目录下的「历史版本」。','只需点「保存设置」。更改目录不会立即迁移原目录中的文件。') -join [Environment]::NewLine
    $defaults=New-SettingsControl Button '恢复默认值' 28 539 120 41
    $cancel=New-SettingsControl Button '取消' 429 539 85 41
    $apply=New-SettingsControl Button '保存设置' 526 539 128 41 15 '#FFFFFF' $true
    $apply.BackColor=[Drawing.ColorTranslator]::FromHtml('#135E9E')
    $apply.FlatAppearance.BorderSize=0
    $form.CancelButton=$cancel
    $form.AcceptButton=$apply
    function Set-SettingsFields($values){
        $workBox.Text=$values.WorkDir
        $saveBox.Text=$values.SaveDir
        $typesBox.Text=($values.Extensions -join '  ')
        $modeList.SelectedIndex=[array]::IndexOf(@('Move','Copy','Off'),$values.Mode)
    }
    function Select-SettingsFolder($box){
        $browser=New-Object Windows.Forms.FolderBrowserDialog
        try{
            $browser.Description='选择文件夹'
            $browser.SelectedPath=$box.Text
            if($browser.ShowDialog($form) -eq 'OK'){$box.Text=$browser.SelectedPath}
        }finally{$browser.Dispose()}
    }
    $cmdBox.Text=$options.Launcher
    $pickCmd.Add_Click({
        $dialog=New-Object Windows.Forms.OpenFileDialog
        try{
            $dialog.Title='选择 Abaqus 启动命令'
            $dialog.Filter='Abaqus 启动命令|*.bat;*.cmd;SMALauncher.exe;abaqus.exe'
            if($dialog.ShowDialog($form) -eq 'OK'){$cmdBox.Text=$dialog.FileName}
        }finally{$dialog.Dispose()}
    })
    Set-SettingsFields $options
    $pickWork.Add_Click({ Select-SettingsFolder $workBox })
    $pickSave.Add_Click({ Select-SettingsFolder $saveBox })
    $defaults.Add_Click({ Set-SettingsFields (Get-AbaqusDefaults) })
    $cancel.Add_Click({ $form.Close() })
    $apply.Add_Click({
        try{
            if($modeList.SelectedIndex -lt 0){throw '请选择整理方式。'}
            $selection=@('Move','Copy','Off')[$modeList.SelectedIndex]
            $values=ConvertTo-AbaqusOptions $workBox.Text $saveBox.Text $typesBox.Text $selection $cmdBox.Text
            if($values.Mode -eq 'Move' -and $values.WorkDir -ne $options.WorkDir -and [IO.Directory]::Exists($values.WorkDir)){
                $count=@([IO.Directory]::GetFiles($values.WorkDir) | Where-Object {$values.Extensions -contains [IO.Path]::GetExtension($_)}).Count
                if($count -gt 0){
                    $msg="所选工作目录已有 $count 个匹配文件。下次退出 CAE 后，这些文件也将移入保存目录。是否继续？"
                    if([Windows.Forms.MessageBox]::Show($form,$msg,'已有文件','YesNo','Warning','Button2') -ne 'Yes'){return}
                }
            }
            Save-AbaqusOptions $values
            [void][Windows.Forms.MessageBox]::Show($form,'已保存。下次从桌面启动 Abaqus CAE 时生效。','保存设置','OK','Information')
            $form.Close()
        } catch {
            [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,'请检查设置','OK','Warning')
        }
    })
    try { [void]$form.ShowDialog() } finally { $form.Dispose() }
}

$current=Get-AbaqusOptions
if($Action -eq 'Defaults'){
    $keep=$current.Launcher
    $current=Get-AbaqusDefaults
    $current.Launcher=$keep
}
$icon=Get-VersionIcon $current.Launcher
if($Action -eq 'Launch'){
    if(![IO.File]::Exists($config)){throw '请先在设置窗口中保存一次。'}
    $params=@{FilePath=$app;WorkingDirectory=$bin;WindowStyle='Hidden'}
    if($Launcher){
        if(![IO.File]::Exists($Launcher) -or $Launcher.Contains('"')){throw '请选择 Abaqus 启动命令。'}
        $params.ArgumentList='--launcher "'+$Launcher+'"'
    }
    Start-Process @params
    return
}
if($Action -eq 'Show'){ $current | ConvertTo-Json; return }
if($Action -eq 'Settings'){ Show-AbaqusSettings $current; return }
if($Action -eq 'Apply'){
    if($PSBoundParameters.ContainsKey('Launcher')){$current.Launcher=$Launcher}
    if($PSBoundParameters.ContainsKey('WorkDir')){$current.WorkDir=$WorkDir}
    if($PSBoundParameters.ContainsKey('SaveDir')){$current.SaveDir=$SaveDir}
    if($PSBoundParameters.ContainsKey('Extensions')){$current.Extensions=@($Extensions)}
    if($PSBoundParameters.ContainsKey('Mode')){$current.Mode=$Mode}
}
$normalized=ConvertTo-AbaqusOptions $current.WorkDir $current.SaveDir ($current.Extensions -join ' ') $current.Mode $current.Launcher
Save-AbaqusOptions $normalized
$normalized | ConvertTo-Json

