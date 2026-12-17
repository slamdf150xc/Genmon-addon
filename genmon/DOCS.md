# Home Assistant Add-on: GenMon

Runs [GenMon](https://github.com/jgyates/genmon) (Generator Monitor) directly inside Home Assistant with Ingress UI support and native Home Assistant Link (`genhalink`) API integration.

## Configuration

All options below are optional. When configured in the add-on UI, they are applied idempotently to the GenMon configuration files on add-on startup. Any additional GenMon settings can be configured directly through the GenMon web interface or by editing the files in `/addons/genmon`.

All configuration files and `kwlog.txt` are stored in `/addons/genmon` on your Home Assistant host so your settings and history persist across updates.

Example add-on configuration:

```yaml
sitename: Home Generator
serial_tcp_ip_address: 10.10.10.35
serial_tcp_port: 6638
generator_size: 26
fuel_type: Natural Gas
enable_genhalink: true
```

### Option: `sitename`

Display name for your generator site shown in the GenMon web interface.

### Option: `serial_tcp_ip_address`

IP address or hostname of your RS-232 to Serial-over-TCP bridge. When set, `use_serial_tcp` is automatically enabled in `genmon.conf`. Leave blank if you configure another connection type manually in `genmon.conf`.

### Option: `serial_tcp_port`

TCP port exposed by your RS-232 to TCP bridge (commonly `6638` or `8899`).

### Option: `generator_size`

Nominal kW rating of your generator (sets `nominalkw` in `genmon.conf`).

### Option: `fuel_type`

Fuel type your generator runs on (`Natural Gas`, `Propane`, `Diesel`, or `Gasoline`).

### Option: `enable_genhalink`

Enables GenMon's native Home Assistant Link add-on (`genhalink`) in `genloader.conf`, serving the API on port `9083` (default: `true`).

## Network Ports

- **`9083/tcp`**: GenMon Home Assistant Link (`genhalink`) REST/WebSocket API.
- **`8000/tcp`**: GenMon Web Interface (disabled by default since Home Assistant Ingress is enabled; assign a host port only if you want direct LAN access).

## Automatic Upstream Updates

This add-on's version tracks upstream GenMon's official `GENMON_VERSION`. When upstream GenMon releases a new version, the repository's GitHub Actions workflow verifies the build and bumps the add-on version automatically so Home Assistant displays an available update.

## Support

- For GenMon application questions or controller compatibility, see the [upstream GenMon repository](https://github.com/jgyates/genmon) and [GenMon Wiki](https://github.com/jgyates/genmon/wiki).
- For Home Assistant add-on issues, please [open an issue on this repository](https://github.com/slamdf150xc/Genmon-addon/issues).

## Authors & Contributors

Maintained by [Randy Brown](https://github.com/slamdf150xc).

## License

MIT License — see [LICENSE.md](https://github.com/slamdf150xc/Genmon-addon/blob/main/LICENSE.md).
