# Changelog

## 0.1.15

- Initial release

## 1.0.0

- Updated to GenMon 2.0.0

## 1.0.3

- Modified `genmon.js` to allow ingress to function correctly

## 1.1.0

    ### `run.sh`
    - The `set_key_value`, `replace_value` and `append_if_missing` functions now check if a value is already correct before attempting a write.
    - Log messages now only appear when a change is actually about to be made.
    - Added `is_key_value_set` which handles regex-based checking of configuration files for specific key-value pairs while accounting for whitespace.
    - The logic for "should I log?" and "should I change?" is now fully contained within the utility functions.
    - The main execution flow is now a simple list of desired states.
    - Added `GENMON_JS_FILE` to the list of readonly paths, targeting the standard location in `/opt/genmon/static/js/genmon.js`.

    ### `Dockerfile`
    - Removed `COPY` command for `genmon.js` as the file will now be modified if needed in the `run.sh` script.

    ### `config.yaml`
    - Removed commented out lines.
