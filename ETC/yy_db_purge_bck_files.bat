# purge backup files older than 15 days
#find /mnt/uHistBck -type f -mtime +15 -exec rm -f {} \;
find /UHist/DATA/SQLBackup -type f -mtime +15 -exec rm -f {} \;
# purge SQL Server logs older than 15 days
find /var/opt/mssql/log -name "errorlog.*" -type f -mtime +15 -exec rm -f {} \;

