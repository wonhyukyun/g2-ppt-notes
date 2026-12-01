using System.Globalization;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Xml.Linq;
using Windows.Devices.Bluetooth;
using Windows.Devices.Bluetooth.Advertisement;
using Windows.Devices.Bluetooth.GenericAttributeProfile;
using Windows.Storage.Streams;

namespace EvenPptClicker;

// iPhone의 EvenPptBridge(클리커 모드)가 보낸 명령을 실제 키·마우스 입력으로 바꾸는 Windows 트레이 앱.
// 메시지(한 줄): n 다음 · p 이전 · b 화면 가리기 · c 클릭 · m dx dy 커서 이동
static class Program
{
    [STAThread]
    static void Main()
    {
        using var mutex = new Mutex(true, "EvenPptClicker.single", out bool first);
        if (!first) return; // 이미 실행 중
        ApplicationConfiguration.Initialize();
        Application.Run(new TrayApp());
    }
}

/// 폰·Windows 언어 설정을 따르는 문구 (한국어 · 영어 · 일본어, 그 밖은 영어)
static class L
{
    static readonly string Lang = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName;
    static readonly Dictionary<string, (string en, string ja)> T = new()
    {
        ["EvenPptClicker — 연결 없음"] = ("EvenPptClicker — not connected", "EvenPptClicker — 未接続"),
        ["USB: 연결됨"] = ("USB: connected", "USB: 接続済み"),
        ["USB: 없음 (Apple Devices 앱 또는 iTunes 필요)"] = ("USB: none (needs the Apple Devices app or iTunes)", "USB: なし (Apple Devices アプリまたは iTunes が必要)"),
        ["USB: 없음"] = ("USB: none", "USB: なし"),
        ["블루투스: 연결됨"] = ("Bluetooth: connected", "Bluetooth: 接続済み"),
        ["블루투스: 찾는 중… (iPhone에서 EvenPptBridge를 앞에 띄워 두세요)"] = ("Bluetooth: searching… (keep EvenPptBridge open on the iPhone)", "Bluetooth: 検索中… (iPhone で EvenPptBridge を前面に)"),
        ["블루투스: 사용할 수 없음"] = ("Bluetooth: unavailable", "Bluetooth: 利用不可"),
        ["마지막 입력: "] = ("Last input: ", "最後の入力: "),
        ["다음 ▶"] = ("Next ▶", "次へ ▶"),
        ["◀ 이전"] = ("◀ Prev", "◀ 前へ"),
        ["화면 가리기"] = ("Blank screen", "画面を隠す"),
        ["클릭"] = ("Click", "クリック"),
        ["사용법: iPhone의 EvenPptBridge → PC 연결 → 클리커 모드"] = ("How to: iPhone EvenPptBridge → PC link → Clicker mode", "使い方: iPhone の EvenPptBridge → PC 接続 → クリッカーモード"),
        ["종료"] = ("Quit", "終了"),
        ["슬라이드 {0}로 이동"] = ("Go to slide {0}", "スライド {0} へ移動"),
        ["EvenPptClicker 연결됨"] = ("EvenPptClicker connected", "EvenPptClicker 接続済み"),
    };
    public static string S(string ko) =>
        Lang == "ko" ? ko : T.TryGetValue(ko, out var t) ? (Lang == "ja" ? t.ja : t.en) : ko;
}

sealed class TrayApp : ApplicationContext
{
    readonly NotifyIcon icon;
    readonly ToolStripMenuItem usbItem = new() { Enabled = false };
    readonly ToolStripMenuItem bleItem = new() { Enabled = false };
    readonly ToolStripMenuItem lastItem = new() { Enabled = false };
    readonly SynchronizationContext ui;
    string? usb, ble, bleNote, last;
    bool usbMissing;

    public TrayApp()
    {
        ui = SynchronizationContext.Current ?? new WindowsFormsSynchronizationContext();
        var menu = new ContextMenuStrip();
        menu.Items.Add(usbItem);
        menu.Items.Add(bleItem);
        menu.Items.Add(lastItem);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(new ToolStripMenuItem(L.S("사용법: iPhone의 EvenPptBridge → PC 연결 → 클리커 모드")) { Enabled = false });
        menu.Items.Add(L.S("종료"), null, (_, _) => { icon!.Visible = false; Application.Exit(); });
        using var s = typeof(TrayApp).Assembly.GetManifestResourceStream("EvenPptClicker.icon.ico");
        icon = new NotifyIcon { Icon = s != null ? new Icon(s) : SystemIcons.Application, ContextMenuStrip = menu, Visible = true };
        Refresh();

        new UsbMux(8793, Handle, st => Post(() => { usb = st; Refresh(); }), missing => Post(() => { usbMissing = missing; Refresh(); })).Start();
        new BleLink(Handle, (name, note) => Post(() => { ble = name; bleNote = note; Refresh(); })).Start();
    }

    void Post(Action a) => ui.Post(_ => a(), null);

    void Refresh()
    {
        usbItem.Text = usb != null ? L.S("USB: 연결됨") + $" · {usb[^Math.Min(6, usb.Length)..]}" : usbMissing ? L.S("USB: 없음 (Apple Devices 앱 또는 iTunes 필요)") : L.S("USB: 없음");
        bleItem.Text = ble != null ? L.S("블루투스: 연결됨") + $" · {ble}" : bleNote ?? L.S("블루투스: 찾는 중… (iPhone에서 EvenPptBridge를 앞에 띄워 두세요)");
        lastItem.Text = L.S("마지막 입력: ") + (last ?? "-");
        var t = usb != null || ble != null ? L.S("EvenPptClicker 연결됨") : L.S("EvenPptClicker — 연결 없음");
        icon.Text = t.Length > 63 ? t[..63] : t;
    }

    void Handle(string line)
    {
        var p = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (p.Length == 0) return;
        switch (p[0])
        {
            case "n": Input.Key(0x22); Note(L.S("다음 ▶")); break;   // Page Down
            case "p": Input.Key(0x21); Note(L.S("◀ 이전")); break;   // Page Up
            case "b": Input.Key(0x42); Note(L.S("화면 가리기")); break; // B
            case "c": Input.Click(); Note(L.S("클릭")); break;
            case "g" when p.Length == 2 && int.TryParse(p[1], out var n) && n > 0:
                Task.Run(() => Input.TypeNumber(n)); Note(string.Format(L.S("슬라이드 {0}로 이동"), n)); break;
            case "m" when p.Length == 3 && int.TryParse(p[1], out var dx) && int.TryParse(p[2], out var dy):
                Input.Move(dx, dy); break;
        }
    }

    void Note(string s) => Post(() => { last = s; Refresh(); });
}

/// SendInput 으로 키·마우스 입력 만들기
static class Input
{
    [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)] struct UNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public UNION u; }
    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);

    const uint MOUSE = 0, KEYBOARD = 1, KEYUP = 0x2, EXTENDED = 0x1;
    const uint MOVE = 0x1, LEFTDOWN = 0x2, LEFTUP = 0x4;

    static void Send(params INPUT[] a) => SendInput((uint)a.Length, a, Marshal.SizeOf<INPUT>());

    public static void Key(ushort vk)
    {
        uint ext = vk is 0x21 or 0x22 or 0x25 or 0x26 or 0x27 or 0x28 ? EXTENDED : 0; // Page Up/Down·방향키는 확장 키
        Send(new INPUT { type = KEYBOARD, u = new UNION { ki = new KEYBDINPUT { wVk = vk, dwFlags = ext } } },
             new INPUT { type = KEYBOARD, u = new UNION { ki = new KEYBDINPUT { wVk = vk, dwFlags = ext | KEYUP } } });
    }

    /// 숫자 키를 차례로 누르고 Enter (PowerPoint·Google Slides 발표 중 번호로 이동)
    public static void TypeNumber(int n)
    {
        // 첫 숫자 뒤와 Enter 앞에 조금 쉰다 (발표 앱이 번호 입력을 준비할 시간)
        var s = n.ToString();
        for (int i = 0; i < s.Length; i++) { Key((ushort)s[i]); Thread.Sleep(i == 0 ? 250 : 90); } // '0'~'9' 의 VK 코드 = 문자 코드
        Thread.Sleep(200);
        Key(0x0D); // Enter
    }

    public static void Move(int dx, int dy) =>
        Send(new INPUT { type = MOUSE, u = new UNION { mi = new MOUSEINPUT { dx = dx, dy = dy, dwFlags = MOVE } } });

    public static void Click() =>
        Send(new INPUT { type = MOUSE, u = new UNION { mi = new MOUSEINPUT { dwFlags = LEFTDOWN } } },
             new INPUT { type = MOUSE, u = new UNION { mi = new MOUSEINPUT { dwFlags = LEFTUP } } });
}

/// USB: Apple Mobile Device Service(usbmuxd, 127.0.0.1:27015)로 iPhone의 8793 포트에 접속
sealed class UsbMux(ushort port, Action<string> onLine, Action<string?> onState, Action<bool> onMissing)
{
    readonly Dictionary<int, string> devices = new();
    readonly HashSet<int> active = new();
    readonly object gate = new();

    public void Start() => new Thread(ListenLoop) { IsBackground = true }.Start();

    static Socket? Open()
    {
        try
        {
            var s = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
            s.Connect("127.0.0.1", 27015);
            return s;
        }
        catch { return null; }
    }

    void ListenLoop()
    {
        while (true)
        {
            using (var s = Open())
            {
                onMissing(s == null);
                if (s != null && Send(s, new() { ["MessageType"] = "Listen" }, 1))
                {
                    Read(s); // Result
                    while (Read(s) is { } m)
                    {
                        var type = m.GetValueOrDefault("MessageType") as string;
                        if (type == "Attached" && m.GetValueOrDefault("DeviceID") is long id)
                        {
                            var props = m.GetValueOrDefault("Properties") as Dictionary<string, object>;
                            if (props?.GetValueOrDefault("ConnectionType") as string != "USB") continue;
                            var serial = props?.GetValueOrDefault("SerialNumber") as string ?? "iPhone";
                            bool start;
                            lock (gate) { devices[(int)id] = serial; start = active.Add((int)id); }
                            if (start) new Thread(() => DeviceLoop((int)id)) { IsBackground = true }.Start();
                        }
                        else if (type == "Detached" && m.GetValueOrDefault("DeviceID") is long did)
                        {
                            lock (gate) devices.Remove((int)did);
                        }
                    }
                }
            }
            Thread.Sleep(3000);
        }
    }

    // 기기가 꽂혀 있는 동안 계속 접속 시도 (EvenPptBridge가 클리커 모드가 아니면 거절 → 2초 뒤 다시)
    void DeviceLoop(int id)
    {
        while (true)
        {
            string? serial;
            lock (gate) devices.TryGetValue(id, out serial);
            if (serial == null) break;
            using (var s = Open())
            {
                var swapped = ((port & 0xff) << 8) | (port >> 8);
                if (s != null && Send(s, new() { ["MessageType"] = "Connect", ["DeviceID"] = (long)id, ["PortNumber"] = (long)swapped }, 2)
                    && Read(s) is { } r && r.GetValueOrDefault("Number") is long n && n == 0)
                {
                    s.Send(Encoding.UTF8.GetBytes($"hi {Environment.MachineName}\n"));
                    onState(serial);
                    ReadLines(s);
                    onState(null);
                }
            }
            Thread.Sleep(2000);
        }
        lock (gate) active.Remove(id);
    }

    void ReadLines(Socket s)
    {
        var buf = new List<byte>();
        var chunk = new byte[4096];
        while (true)
        {
            int n;
            try { n = s.Receive(chunk); } catch { return; }
            if (n <= 0) return;
            buf.AddRange(chunk.AsSpan(0, n).ToArray());
            int i;
            while ((i = buf.IndexOf((byte)'\n')) >= 0)
            {
                var line = Encoding.UTF8.GetString(buf.GetRange(0, i).ToArray());
                buf.RemoveRange(0, i + 1);
                if (line.Length > 0) onLine(line);
            }
        }
    }

    // ---- usbmux 메시지: 16바이트 헤더 + XML plist ----

    static bool Send(Socket s, Dictionary<string, object> body, uint tag)
    {
        body["ClientVersionString"] = "EvenPptClicker"; body["ProgName"] = "EvenPptClicker"; body["kLibUSBMuxVersion"] = 3L;
        var xml = Encoding.UTF8.GetBytes(Plist.Write(body));
        var h = new byte[16];
        BitConverter.GetBytes((uint)(16 + xml.Length)).CopyTo(h, 0);
        BitConverter.GetBytes(1u).CopyTo(h, 4);
        BitConverter.GetBytes(8u).CopyTo(h, 8);
        BitConverter.GetBytes(tag).CopyTo(h, 12);
        try { s.Send(h.Concat(xml).ToArray()); return true; } catch { return false; }
    }

    static byte[]? Exact(Socket s, int n)
    {
        var b = new byte[n]; int got = 0;
        try { while (got < n) { var r = s.Receive(b, got, n - got, SocketFlags.None); if (r <= 0) return null; got += r; } }
        catch { return null; }
        return b;
    }

    static Dictionary<string, object>? Read(Socket s)
    {
        var h = Exact(s, 16);
        if (h == null) return null;
        var len = (int)BitConverter.ToUInt32(h, 0);
        if (len < 16) return null;
        var body = Exact(s, len - 16);
        return body == null ? null : Plist.Read(Encoding.UTF8.GetString(body)) as Dictionary<string, object>;
    }
}

/// 아주 작은 XML plist 읽기·쓰기 (usbmux 메시지용)
static class Plist
{
    public static string Write(Dictionary<string, object> d)
    {
        static XElement V(object v) => v switch
        {
            long l => new XElement("integer", l),
            int i => new XElement("integer", i),
            bool b => new XElement(b ? "true" : "false"),
            Dictionary<string, object> m => new XElement("dict", m.SelectMany(kv => new[] { new XElement("key", kv.Key), V(kv.Value) })),
            _ => new XElement("string", v.ToString()),
        };
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n" + new XElement("plist", new XAttribute("version", "1.0"), V(d));
    }

    public static object? Read(string xml)
    {
        try { return Val(XDocument.Parse(xml).Root!.Elements().First()); } catch { return null; }
    }

    static object? Val(XElement e) => e.Name.LocalName switch
    {
        "dict" => Dict(e),
        "array" => e.Elements().Select(Val).ToList(),
        "integer" => long.Parse(e.Value),
        "true" => true,
        "false" => false,
        _ => e.Value,
    };

    static Dictionary<string, object> Dict(XElement e)
    {
        var d = new Dictionary<string, object>();
        var items = e.Elements().ToList();
        for (int i = 0; i + 1 < items.Count; i += 2) d[items[i].Value] = Val(items[i + 1])!;
        return d;
    }
}

/// 블루투스: iPhone이 광고하는 EvenPptBridge 서비스를 찾아 알림을 구독
/// (iOS는 앱이 뒤에 있으면 Windows에서 광고가 안 보일 수 있어서, 처음 연결할 때는 EvenPptBridge를 앞에 띄워 둔다)
sealed class BleLink(Action<string> onLine, Action<string?, string?> onState)
{
    static readonly Guid Service = Guid.Parse("6E3A0001-5C4B-4E2B-9F59-0B7E2D9C1A01");
    static readonly Guid Event = Guid.Parse("6E3A0002-5C4B-4E2B-9F59-0B7E2D9C1A01");
    BluetoothLEAdvertisementWatcher? watcher;
    BluetoothLEDevice? device;
    GattCharacteristic? ch;
    int connecting;

    public void Start()
    {
        try
        {
            watcher = new BluetoothLEAdvertisementWatcher { ScanningMode = BluetoothLEScanningMode.Active };
            watcher.AdvertisementFilter.Advertisement.ServiceUuids.Add(Service);
            watcher.Received += async (_, a) => await Connect(a.BluetoothAddress);
            watcher.Start();
        }
        catch
        {
            onState(null, L.S("블루투스: 사용할 수 없음"));
        }
    }

    async Task Connect(ulong address)
    {
        if (device != null || Interlocked.Exchange(ref connecting, 1) == 1) return;
        try
        {
            var dev = await BluetoothLEDevice.FromBluetoothAddressAsync(address);
            if (dev == null) return;
            var svcs = await dev.GetGattServicesForUuidAsync(Service, BluetoothCacheMode.Uncached);
            var svc = svcs.Services.FirstOrDefault();
            if (svc == null) { dev.Dispose(); return; }
            var chars = await svc.GetCharacteristicsForUuidAsync(Event, BluetoothCacheMode.Uncached);
            var c = chars.Characteristics.FirstOrDefault();
            if (c == null) { dev.Dispose(); return; }
            c.ValueChanged += (_, e) =>
            {
                var r = DataReader.FromBuffer(e.CharacteristicValue);
                var bytes = new byte[r.UnconsumedBufferLength];
                r.ReadBytes(bytes);
                onLine(Encoding.UTF8.GetString(bytes));
            };
            var st = await c.WriteClientCharacteristicConfigurationDescriptorAsync(GattClientCharacteristicConfigurationDescriptorValue.Notify);
            if (st != GattCommunicationStatus.Success) { dev.Dispose(); return; }
            dev.ConnectionStatusChanged += (d, _) =>
            {
                if (d.ConnectionStatus == BluetoothConnectionStatus.Disconnected)
                {
                    device = null; ch = null;
                    onState(null, null);
                    d.Dispose();
                }
            };
            device = dev; ch = c;
            onState(dev.Name is { Length: > 0 } n ? n : "iPhone", null);
        }
        catch { }
        finally { Interlocked.Exchange(ref connecting, 0); }
    }
}
