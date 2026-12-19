# JVM Quick Reference (CLI & Container Tuning)

## Essential Diagnostic Commands
```bash
jcmd -l                                  # List local JVM PIDs
jcmd <pid> Thread.print                  # Full thread dump + deadlock detection
jcmd <pid> GC.class_histogram            # Live object histogram (avoid :live in prod)
jcmd <pid> GC.heap_dump /tmp/heap.hprof  # Capture heap dump
jcmd <pid> VM.native_memory summary      # Requires -XX:NativeMemoryTracking=summary
jcmd <pid> VM.flags                      # Print active JVM flags
jstat -gcutil <pid> 1000                 # GC utilization every 1s
javap -c -p MyClass.class                # Disassemble bytecode
```

## Baseline Container Flags (Java 17 / 21)
```bash
-XX:InitialRAMPercentage=50.0
-XX:MaxRAMPercentage=70.0
-XX:MaxMetaspaceSize=256m
-XX:+UseG1GC
-XX:+HeapDumpOnOutOfMemoryError
-XX:HeapDumpPath=/tmp/oom.hprof
-XX:+ExitOnOutOfMemoryError
-Xlog:gc*:file=/tmp/gc.log:time,uptime:filecount=5,filesize=20m
```

## Windows PowerShell Quick JAVA_HOME Switch
```powershell
$env:JAVA_HOME = "C:\Program Files\Java\jdk-21"
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
java -version
```
