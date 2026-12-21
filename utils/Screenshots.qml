pragma Singleton

import Quickshell
import Caelestia
import Caelestia.Config

// What screenshots are called when saved (services.screenshots.fileName)
Singleton {
    function fileName(date: date): string {
        return format(GlobalConfig.services.screenshots.fileName, date);
    }

    function format(pattern: string, date: date): string {
        const pad = n => String(n).padStart(2, "0");
        const parts = {
            yyyy: date.getFullYear(),
            yy: pad(date.getFullYear() % 100),
            MM: pad(date.getMonth() + 1),
            dd: pad(date.getDate()),
            HH: pad(date.getHours()),
            mm: pad(date.getMinutes()),
            ss: pad(date.getSeconds())
        };
        const name = pattern.replace(/yyyy|yy|MM|dd|HH|mm|ss/g, p => parts[p]).replace(/\//g, "-").trim();
        return `${name || "Screenshot"}.png`;
    }

    // A path in dir no file has yet: the name, then name-2, name-3...
    function freePath(dir: string, date: date): string {
        const base = fileName(date).slice(0, -4);
        let path = `${dir}/${base}.png`;
        for (let i = 2; CUtils.fileExists(path); i++)
            path = `${dir}/${base}-${i}.png`;
        return path;
    }
}
