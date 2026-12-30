-- uHistorian deployment: base data
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
-- Tag group 1 must exist: trigger insertTags adds every new tag to it
SET IDENTITY_INSERT [dbo].[TagGroup] ON;
INSERT [dbo].[TagGroup] ([GroupID], [Name]) VALUES (1, N'All Tags');
SET IDENTITY_INSERT [dbo].[TagGroup] OFF;

-- ConfigEmail
INSERT [dbo].[ConfigEmail] ([ID], [EmailFrom], [EmailTo], [SMSTo], [SMTPServer], [SMTPPort], [SMTPUser], [SMTPPassword], [SubjectPrefix], [EmailSubject], [EmailMessage], [SMSTopic], [WatchDogFrequency], [WatchDogModule], [WatchDogTag], [UpdatedBy], [UpdatedDT]) VALUES (1, N'', N'', N'', N'smtp.gmail.com', 465, N'', N'', N'', N'Notification de la passerelle UHistorian', N'Voir la liste  ci-dessous.', N'Notification de la passerelle UHistorian', 120, 0, 1, N'install', GETDATE());

-- ConfigMain
INSERT [dbo].[ConfigMain] ([ID], [ClientName], [ContactName], [ContactPhone], [ContactEmail], [MaxTag], [MaxModule], [ClientTagPrefix], [ReleaseDate], [ReleaseVersion], [UpdatedBy], [UpdatedDT]) VALUES (1, N'My Company', N'', N'', N'', 250, 30, N'UH', CAST(N'2021-12-17' AS Date), N'2.10.00', N'install', GETDATE());

-- ContactSMSProvider
SET IDENTITY_INSERT [dbo].[ContactSMSProvider] ON;
INSERT [dbo].[ContactSMSProvider] ([ProviderID], [ProviderName], [EmailExtension]) VALUES (1, N'Pushover', N'a_Pushover');
INSERT [dbo].[ContactSMSProvider] ([ProviderID], [ProviderName], [EmailExtension]) VALUES (2, N'Telegram', N'a_Telegram');
SET IDENTITY_INSERT [dbo].[ContactSMSProvider] OFF;

-- DataSource
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (1, N'NotAssigned');
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (2, N'Calculation');
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (3, N'External');
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (4, N'Totalizer');
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (5, N'MQTT');
INSERT [dbo].[DataSource] ([DataSourceID], [DataSourceName]) VALUES (6, N'OpenWeather');

-- DataType
INSERT [dbo].[DataType] ([DataType]) VALUES (N'DIGITAL');
INSERT [dbo].[DataType] ([DataType]) VALUES (N'FLOAT32');
INSERT [dbo].[DataType] ([DataType]) VALUES (N'INT32');

-- DigitalSet
INSERT [dbo].[DigitalSet] ([DigitalSetID], [DigitalSetName], [Protected]) VALUES (1, N'System', 1);
INSERT [dbo].[DigitalSet] ([DigitalSetID], [DigitalSetName], [Protected]) VALUES (2, N'PORTES', 0);
INSERT [dbo].[DigitalSet] ([DigitalSetID], [DigitalSetName], [Protected]) VALUES (4, N'DirectionVent', 0);

-- DigitalSetState
SET IDENTITY_INSERT [dbo].[DigitalSetState] ON;
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (1, 0, N'Failure', 5);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (1, 1, N'Success', 6);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (2, 0, N'Ferme', 7);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (2, 1, N'Ouvert', 8);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (4, 1, N'North', 12);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (4, 2, N'East', 13);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (4, 3, N'South', 14);
INSERT [dbo].[DigitalSetState] ([DigitalSetID], [DigitalSetStateID], [DigitalSetStateName], [DjangoKey]) VALUES (4, 4, N'West', 15);
SET IDENTITY_INSERT [dbo].[DigitalSetState] OFF;

-- EventStatus
INSERT [dbo].[EventStatus] ([StatusCode], [Status]) VALUES (0, N'NA');
INSERT [dbo].[EventStatus] ([StatusCode], [Status]) VALUES (1, N'LEV' + NCHAR(201));
INSERT [dbo].[EventStatus] ([StatusCode], [Status]) VALUES (2, N'ABAISS' + NCHAR(201));
INSERT [dbo].[EventStatus] ([StatusCode], [Status]) VALUES (4, N'ARRIV' + NCHAR(201));
INSERT [dbo].[EventStatus] ([StatusCode], [Status]) VALUES (5, N'D' + NCHAR(201) + N'PART');

-- EventType
INSERT [dbo].[EventType] ([EventCode], [EventType]) VALUES (0, N'<*>');
INSERT [dbo].[EventType] ([EventCode], [EventType]) VALUES (1, N'Notification');
INSERT [dbo].[EventType] ([EventCode], [EventType]) VALUES (2, N'Chargement');

-- MessageProgram
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (1, N'Calculator');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (2, N'DataCollect');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (4, N'Notification');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (5, N'RESTEngine');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (6, N'WatchDog');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (8, N'Totalizer');
INSERT [dbo].[MessageProgram] ([ProgrammID], [ProgramName]) VALUES (9, N'OPC-UA');

-- MessageType
INSERT [dbo].[MessageType] ([MessageCode], [Description]) VALUES (1, N'Info');
INSERT [dbo].[MessageType] ([MessageCode], [Description]) VALUES (2, N'Warning');
INSERT [dbo].[MessageType] ([MessageCode], [Description]) VALUES (3, N'Error');

-- DeviceType
INSERT [dbo].[DeviceType] ([DeviceType]) VALUES (N'MQTT');
INSERT [dbo].[DeviceType] ([DeviceType]) VALUES (N'YoctoCellular');
INSERT [dbo].[DeviceType] ([DeviceType]) VALUES (N'YoctoEthernet');
INSERT [dbo].[DeviceType] ([DeviceType]) VALUES (N'YoctoWifi');

-- NotificationPriority
INSERT [dbo].[NotificationPriority] ([PriorityID], [NotificationPriority]) VALUES (1, N'URGENT');
INSERT [dbo].[NotificationPriority] ([PriorityID], [NotificationPriority]) VALUES (2, N'MODERATE');
INSERT [dbo].[NotificationPriority] ([PriorityID], [NotificationPriority]) VALUES (3, N'LOW');

-- ParameterType
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (1, N'Site', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (2, N'Email', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (3, N'WatchDog', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (4, N'Contacts', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (5, N'Digital State', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (6, N'Interface Open Weather', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (7, N'Interface MQTT', 1);
INSERT [dbo].[ParameterType] ([ParameterType], [ParamTypeDescription], [Active]) VALUES (8, N'Services uHistorian', 1);

-- SensorType
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'0-10VoltRx', N'RX010V01', N'YGenericSensor.FindGenericSensor', N'Yocto0-10VRx', 0, 1, N'genericSensor', N'voltage', 2, N'V', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'4-20mAmp', N'RX420MA', N'YGenericSensor.FindGenericSensor', N'Yocto-4-20mA-Rx', 0, 1, N'genericSensor', N'current', 2, N'mA', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Amp', N'YAMPMK', N'YCurrent.FindCurrent', N'Yocto-Amp', 0, 1, N'current', N'current', 1, N'A', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'ElectrocondSoil', N'SDI5TE', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'electrocond', 1, N'microS/m', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'ElectrocondSoil', N'SDIT12', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'electrocond', 1, N'microS/m', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'HumidityAir', N'METEOMK', N'YHumidity.FindHumidity', N'Yocto-Meteo', 0, 1, N'humidity', N'humidity', 1, N'Pct', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'HumiditySoil', N'SDI5TE', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'humidity', 1, N'VWC', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'HumiditySoil', N'SDIT12', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'humidity', 1, N'VWC', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Latitude', N'YGNSSMK', N'YLatitude.FindLatitude', N'Yocto-GPS', 0, 1, N'latitude', N'latitude', 1, N'deg', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'LIDAR485', N'LIDAR', N'RS485', N'TF02i', 0, 1, NULL, N'distance', 1, N'cm', N'Administrateur', CAST(N'2022-01-21T00:04:31.513' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Light', N'LIGHTMK', N'YLightSensor.FindLightSensor', N'Yocto-Light-V3', 0, 1, N'lightSensor', N'brightness', 1, N'lm', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Longitude', N'YGNSSMK', N'YLongitude.FindLongitude', N'Yocto-GPS', 0, 1, N'longitude', N'longitude', 1, N'deg', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Maxi-IO', N'MAXIIO02', N'YDigitalIO.FindDigitalIO', N'Yocto-Maxi-IO', 0, 1, N'digitalIO', N'status', 1, NULL, N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'MaxiCoupler', N'YMXCOUPL', N'YRelay.FindRelay', N'Yocto-MaxiCoupler', 1, 1, N'relay', N'status', 8, NULL, N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'MaxiPowerRelay', N'MXPWRRLY', N'YRelay.FindRelay', N'Yocto-MaxiPowerRelay', 1, 1, N'relay', N'status', 5, NULL, N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'PressureAir', N'METEOMK', N'YPressure.FindPressure', N'Yocto-Meteo', 0, 1, N'pressure', N'pressure', 1, N'kPa', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'RainRate', N'PLV96', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor1', N'raintrate', 1, N'mm/hr', N'Administrateur', CAST(N'2021-03-14T20:38:00.000' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Scale', N'YWBRIDG', N'YWeighScale.FindWeighScale', N'Yocto-Bridge', 0, 1, N'weighScale1', N'weight', 1, N'kg', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'ScaleMulti', N'YWMBRDG1', N'YMultiCellWeighScale.FindMultiCellWeighScale', N'Yocto-MaxiBridge', 0, 1, N'multiCellWeighScale', N'weight', 1, N'g', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'SingleRelay', N'RELAYLO1', N'YRelay.FindRelay', N'Yocto-PowerRelay', 1, 1, N'relay', N'status', 2, NULL, N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Temperature', N'YWBRIDG', N'YWeighScale.FindWeighScale', N'Yocto-Bridge', 0, 1, N'temperature', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Temperature', N'YWMBRDG1', N'YMultiCellWeighScale.FindMultiCellWeighScale', N'Yocto-MaxiBridge', 0, 1, N'temperature', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'TemperatureAir', N'METEOMK', N'YTemperature.FindTemperature', N'Yocto-Meteo', 0, 1, N'temperature', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'TemperatureAir', N'TMPSENS', N'YTemperature.FindTemperature', N'Yocto-Temperature', 0, 1, N'temperature', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'TemperatureSoil', N'SDI5TE', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'TemperatureSoil', N'SDIT12', N'YGenericSensor.FindGenericSensor', N'Yocto-Serial', 0, 1, N'genericSensor', N'temperature', 1, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Thermocouple', N'THRMCPL', N'YTemperature.FindTemperature', N'Yocto-Thermocouple', 0, 1, N'temperature', N'temperature', 2, N'C', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Volt', N'VOLTAGE', N'YVoltage.FindVoltage', N'Yocto-Volt', 0, 1, N'voltage1', N'voltage', 1, N'V', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));
INSERT [dbo].[SensorType] ([SensorType], [DeviceType], [DeviceName], [ProductName], [IsControl], [IsDataCollect], [PropertySuffix], [ValueName], [NbrOfOutput], [Unit], [UpdatedBy], [UpdatedDT]) VALUES (N'Watt', N'YWATTMK', N'YPower.FindPower', N'Yocto-Watt', 0, 1, N'power', N'power', 1, N'W', N'Administrateur', CAST(N'2021-12-08T14:42:31.520' AS DateTime));

-- TagPythonMathFunction
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (1, N'math.sin', N'Sinus', N'(Angle(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (2, N'math.cos', N'Cosinus', N'(Angle(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (3, N'math.tan', N'Tangent', N'(Angle(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (4, N'math.log', N'Log natural', N'(Value(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (5, N'math.log10', N'Log base 10', N'(Value(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (6, N'math.exp', N'Exponent', N'(Value(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (7, N'math.sqrt', N'Square root', N'(Value(real))');
INSERT [dbo].[TagPythonMathFunction] ([FunctionID], [MathFunction], [Description], [Arguments]) VALUES (8, N'math.pi', N'Pi (3.1416' + NCHAR(8230) + N')', N'');

-- TextLib
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1000, N'UHistorian - Read failure of ', N'UHistorian - Panne lecture de ', N'UHistorian - Fallo de lectura de', N'sa', CAST(N'2022-04-11T20:55:53.577' AS DateTime));
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1001, N'UHistorian - Failure to read Modules ***', N'UHistorian - Panne lecture des Modules *** ', N'No leer los m' + NCHAR(243) + N'dulos ***', N'sa', CAST(N'2022-04-11T20:55:53.643' AS DateTime));
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1002, N'A total of ', N'Un total de ', N'Un total de ', N'sa', CAST(N'2022-04-11T20:55:53.723' AS DateTime));
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1003, N' modules have not been updated. See the list below.', N' modules n`ont pas ' + NCHAR(233) + N't' + NCHAR(233) + N' mis a jour.  Voir la liste ci-dessous.', N' m' + NCHAR(243) + N'dulos no han sido actualizados. Vea la lista a continuaci' + NCHAR(243) + N'n.', N'sa', CAST(N'2022-04-11T20:55:53.780' AS DateTime));
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1004, N'UHistorian - Failure to read Tags ***', N'UHistorian - Panne Lecture de Tags *** ', N'No leer los Tags ***', N'sa', CAST(N'2022-04-11T20:55:53.857' AS DateTime));
INSERT [dbo].[TextLib] ([ID], [txtEN], [txtFR], [txtSP], [UpdatedBy], [UpdatedDT]) VALUES (1005, N' tags have not been updated. See the list below.', N' tags n`ont pas ' + NCHAR(233) + N't' + NCHAR(233) + N' mis a jour.  Voir la liste ci-dessous.', N' tags no han sido actualizados. Vea la lista a continuaci' + NCHAR(243) + N'n.', N'sa', CAST(N'2022-04-11T20:55:53.950' AS DateTime));

-- Tags
SET IDENTITY_INSERT [dbo].[Tags] ON;
INSERT [dbo].[Tags] ([TagID], [TagGUID], [TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [DataType], [DigitalSetID], [PushPull], [TagType], [Equation], [SignalToValueEq], [Zero], [Span], [Typical], [DisplayDigits], [StepChange], [LowLowLimit], [LowLimit], [HighLimit], [HighHighLimit], [Notes], [ArchiveRate], [ScanRate], [DeadBand], [DeadBandPct], [DeadbandPctSwitch], [ExceptionVal], [ExceptionPct], [ExceptionPctSwitch], [ScanState], [Status], [RecordID], [TotalizerType], [TotalSourceTagID], [TotalTimeUnit], [TotalStartDate], [InstrumentTag], [DataSource]) VALUES (1, N'8ff763a0-4dc8-4609-af22-4c5f95115771', N'UH:SINUSOID:15sec.cv', N'15 Seconds Cycle Sinusoid', N'SINUSOID', N'', N'', N'FLOAT32', NULL, 0, 2, N'CalcSinus(100)', N'', 0, 100, 50, 1, 0, NULL, NULL, NULL, NULL, N'', 60, 1, 5, 0, 0, 0, 0, 0, 1, 0, NULL, 0, NULL, NULL, NULL, N'', 2);
INSERT [dbo].[Tags] ([TagID], [TagGUID], [TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [DataType], [DigitalSetID], [PushPull], [TagType], [Equation], [SignalToValueEq], [Zero], [Span], [Typical], [DisplayDigits], [StepChange], [LowLowLimit], [LowLimit], [HighLimit], [HighHighLimit], [Notes], [ArchiveRate], [ScanRate], [DeadBand], [DeadBandPct], [DeadbandPctSwitch], [ExceptionVal], [ExceptionPct], [ExceptionPctSwitch], [ScanState], [Status], [RecordID], [TotalizerType], [TotalSourceTagID], [TotalTimeUnit], [TotalStartDate], [InstrumentTag], [DataSource]) VALUES (2, N'e1c202e7-ef66-4cdc-8635-28eebcb9c523', N'UH:DEMO:WhiteNoise.cv', N'Valeurs al' + NCHAR(233) + N'atoires (White Noise)', N'', N'', N'', N'FLOAT32', NULL, 1, 2, N'WhiteNoise(40)', N'', 0, 100, 50, 1, 0, NULL, NULL, NULL, NULL, N'', 60, 1, 20, 0, 0, 0, 0, 0, 1, 0, NULL, 0, NULL, NULL, NULL, N'', 2);
SET IDENTITY_INSERT [dbo].[Tags] OFF;

-- TagGroupTag rows are created by trigger insertTags; only set their RecordID
UPDATE [dbo].[TagGroupTag] SET [RecordID] = 1 WHERE [GroupID] = 1 AND [TagID] = 1;
UPDATE [dbo].[TagGroupTag] SET [RecordID] = 2 WHERE [GroupID] = 1 AND [TagID] = 2;

COMMIT TRANSACTION;
GO
DBCC CHECKIDENT ('dbo.Tags', RESEED, 2);
DBCC CHECKIDENT ('dbo.DigitalSetState', RESEED, 15);
GO
