-- uHistorian deployment: tables, views, indexes and constraints
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/****** Object:  Table [dbo].[Tags]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[Tags](
	[TagID] [int] IDENTITY(1,1) NOT NULL,
	[TagGUID] [uniqueidentifier] NOT NULL,
	[TagName] [varchar](50) NULL,
	[Description] [varchar](100) NULL,
	[DescriptionShort] [varchar](15) NULL,
	[EngUnit] [varchar](15) NULL,
	[SignalEngUnit] [varchar](15) NULL,
	[DataType] [varchar](10) NULL,
	[DigitalSetID] [int] NULL,
	[PushPull] [bit] NULL,
	[TagType] [int] NULL,
	[Equation] [varchar](500) NULL,
	[SignalToValueEq] [varchar](500) NULL,
	[Zero] [float] NULL,
	[Span] [float] NULL,
	[Typical] [float] NULL,
	[DisplayDigits] [int] NULL,
	[StepChange] [bit] NULL,
	[LowLowLimit] [float] NULL,
	[LowLimit] [float] NULL,
	[HighLimit] [float] NULL,
	[HighHighLimit] [float] NULL,
	[Notes] [varchar](100) NULL,
	[ArchiveRate] [int] NULL,
	[ScanRate] [int] NOT NULL,
	[DeadBand] [float] NULL,
	[DeadBandPct] [float] NULL,
	[DeadbandPctSwitch] [bit] NULL,
	[ExceptionVal] [float] NULL,
	[ExceptionPct] [float] NULL,
	[ExceptionPctSwitch] [bit] NULL,
	[ScanState] [bit] NULL,
	[Status] [int] NULL,
	[RecordID] [int] NULL,
	[TotalizerType] [int] NULL,
	[TotalSourceTagID] [int] NULL,
	[TotalTimeUnit] [int] NULL,
	[TotalStartDate] [datetime] NULL,
	[InstrumentTag] [varchar](100) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
	[DataSource] [int] NULL,
	[SensorID] [int] NULL,
 CONSTRAINT [KeyTagID] PRIMARY KEY CLUSTERED 
(
	[TagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[TagData]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagData](
	[RecID] [uniqueidentifier] NOT NULL,
	[TagID] [int] NOT NULL,
	[TimeStamp] [datetime] NOT NULL,
	[Value] [float] NOT NULL,
	[Notes] [varchar](50) NULL,
	[Signal] [float] NULL,
	[TimeStampUTC] [datetime] NULL,
	[QualityState] [int] NULL,
 CONSTRAINT [PK_TagsData] PRIMARY KEY CLUSTERED 
(
	[RecID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vwTagsTagData_ForCalc]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE VIEW [dbo].[vwTagsTagData_ForCalc]
AS
SELECT        dbo.Tags.TagID AS Expr1, dbo.Tags.TagName, dbo.TagData.TimeStamp, dbo.TagData.Value, dbo.Tags.DataSource
FROM            dbo.Tags INNER JOIN
                         dbo.TagData ON dbo.Tags.TagID = dbo.TagData.TagID
GO
/****** Object:  Table [dbo].[EventType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[EventType](
	[EventCode] [int] NOT NULL,
	[EventType] [varchar](50) NOT NULL,
 CONSTRAINT [PK_EventType] PRIMARY KEY CLUSTERED 
(
	[EventCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[EventStatus]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[EventStatus](
	[StatusCode] [int] NOT NULL,
	[Status] [varchar](15) NULL,
 CONSTRAINT [PK_EventStatus] PRIMARY KEY CLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[EventViewer]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[EventViewer](
	[EventID] [int] IDENTITY(1,1) NOT NULL,
	[EventCode] [int] NULL,
	[TimeStamp] [datetime] NULL,
	[StartTime] [datetime] NULL,
	[EndTime] [datetime] NULL,
	[Duration] [int] NULL,
	[DurationStr] [varchar](10) NULL,
	[StatusCode] [int] NULL,
	[NotificationID] [int] NULL,
	[ConditionString] [varchar](500) NULL,
	[Comments] [varchar](500) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
	[OtherID] [int] NULL,
	[Active] [bit] NULL,
 CONSTRAINT [PK_EventHistory] PRIMARY KEY CLUSTERED 
(
	[EventID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vwEventViewer]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE VIEW [dbo].[vwEventViewer]
AS
SELECT        dbo.EventViewer.EventID, dbo.EventViewer.EventCode, dbo.EventViewer.TimeStamp, dbo.EventViewer.StartTime, dbo.EventViewer.EndTime, dbo.EventViewer.ConditionString, dbo.EventViewer.NotificationID, 
                         dbo.EventViewer.Comments, dbo.EventViewer.UpdatedBy, dbo.EventViewer.UpdatedDT, dbo.EventType.EventType, dbo.EventViewer.StatusCode, dbo.EventStatus.Status, dbo.EventViewer.Duration, dbo.EventViewer.DurationStr, 
                         dbo.EventViewer.OtherID, dbo.EventViewer.Active
FROM            dbo.EventViewer INNER JOIN
                         dbo.EventType ON dbo.EventViewer.EventCode = dbo.EventType.EventCode INNER JOIN
                         dbo.EventStatus ON dbo.EventViewer.StatusCode = dbo.EventStatus.StatusCode
GO
/****** Object:  Table [dbo].[TagSnapshot]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagSnapshot](
	[TagID] [int] NOT NULL,
	[Signal] [real] NULL,
	[Value] [real] NULL,
	[TimeStamp] [datetime] NULL,
	[TimeStampUTC] [datetime] NULL,
	[ArchiveRate] [int] NULL,
	[NextArchive] [datetime] NULL,
	[LastTotalTimeStamp] [datetime] NULL,
	[LastStoredValue] [real] NULL,
	[LastStoredTimeStamp] [datetime] NULL,
	[DeadBand] [real] NULL,
	[StepChange] [bit] NULL,
 CONSTRAINT [PK_TagSnapshot] PRIMARY KEY CLUSTERED 
(
	[TagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vwTagSnapShot_Tags]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
-- Snapshot view, written to by the services (UPDATE ... SET Value=...):
-- kept to two tables; SensorName replaced by SensorID (no service reads SensorName)
CREATE   VIEW dbo.vwTagSnapShot_Tags
AS
SELECT dbo.TagSnapshot.TagID, dbo.Tags.TagGUID, dbo.Tags.TagName, dbo.Tags.Description, dbo.Tags.EngUnit, dbo.Tags.SignalEngUnit,
       dbo.Tags.DataType, dbo.Tags.SensorID, dbo.Tags.Equation, dbo.Tags.TagType, dbo.Tags.SignalToValueEq, dbo.Tags.Zero,
       dbo.Tags.Span, dbo.Tags.Typical, dbo.Tags.DisplayDigits, dbo.Tags.LowLowLimit, dbo.Tags.LowLimit, dbo.Tags.HighLimit,
       dbo.Tags.HighHighLimit, dbo.Tags.Notes, dbo.Tags.ArchiveRate, dbo.Tags.ScanState, dbo.Tags.Status,
       dbo.TagSnapshot.Signal, dbo.TagSnapshot.Value, dbo.TagSnapshot.TimeStamp, dbo.TagSnapshot.TimeStampUTC,
       dbo.Tags.TotalizerType, dbo.Tags.TotalSourceTagID, dbo.Tags.TotalTimeUnit, dbo.Tags.InstrumentTag,
       dbo.Tags.DescriptionShort, dbo.Tags.ScanRate, dbo.Tags.DataSource
FROM dbo.TagSnapshot
LEFT OUTER JOIN dbo.Tags ON dbo.TagSnapshot.TagID = dbo.Tags.TagID;
GO
/****** Object:  View [dbo].[vwTagDataTags_REST]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE VIEW [dbo].[vwTagDataTags_REST]
AS
SELECT        dbo.TagData.TagID, dbo.TagData.TimeStamp, dbo.TagData.Value, dbo.Tags.TagName, dbo.Tags.DataSource
FROM            dbo.TagData LEFT OUTER JOIN
                         dbo.Tags ON dbo.TagData.TagID = dbo.Tags.TagID
GO
/****** Object:  View [dbo].[vwTagsSnapshot_TOT]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE VIEW [dbo].[vwTagsSnapshot_TOT]
AS
SELECT        dbo.Tags.TagID, dbo.Tags.TagName, dbo.Tags.Description, dbo.Tags.TotalizerType, dbo.Tags.TotalSourceTagID, dbo.TagSnapshot.Signal, dbo.TagSnapshot.Value, dbo.TagSnapshot.TimeStamp, 
                         dbo.TagSnapshot.TimeStampUTC, dbo.TagSnapshot.ArchiveRate, dbo.TagSnapshot.NextArchive, dbo.TagSnapshot.LastTotalTimeStamp, dbo.Tags.TagType, dbo.Tags.TotalTimeUnit, dbo.Tags.ScanState, 
                         dbo.Tags.DataSource
FROM            dbo.Tags INNER JOIN
                         dbo.TagSnapshot ON dbo.Tags.TagID = dbo.TagSnapshot.TagID
GO
/****** Object:  Table [dbo].[TagGroupTag]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagGroupTag](
	[GroupID] [int] NOT NULL,
	[TagID] [int] NOT NULL,
	[RecordID] [int] NULL,
 CONSTRAINT [PK_TagGroupTag] PRIMARY KEY CLUSTERED 
(
	[GroupID] ASC,
	[TagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vwTagGroupTag_REST]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE VIEW [dbo].[vwTagGroupTag_REST]
AS
SELECT        dbo.TagGroupTag.TagID, dbo.TagGroupTag.GroupID, dbo.TagSnapshot.Value, dbo.TagSnapshot.TimeStamp, dbo.TagSnapshot.ArchiveRate, dbo.Tags.EngUnit, dbo.Tags.DisplayDigits, dbo.Tags.TagName
FROM            dbo.Tags RIGHT OUTER JOIN
                         dbo.TagGroupTag ON dbo.Tags.TagID = dbo.TagGroupTag.TagID LEFT OUTER JOIN
                         dbo.TagSnapshot ON dbo.TagGroupTag.TagID = dbo.TagSnapshot.TagID
GO
/****** Object:  Table [dbo].[DeviceSensor]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DeviceSensor](
	[DeviceID] [int] NOT NULL,
	[SensorID] [int] NOT NULL,
	[SensorName] [varchar](50) NULL,
	[UnitOfMeasure] [varchar](20) NULL,
	[Description] [varchar](50) NULL,
	[SensorType] [varchar](30) NULL,
	[Notes] [varchar](250) NULL,
	[RecordID] [int] IDENTITY(1,1) NOT NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_DeviceSensor] PRIMARY KEY CLUSTERED 
(
	[DeviceID] ASC,
	[SensorID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DataSource]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DataSource](
	[DataSourceID] [int] NOT NULL,
	[DataSourceName] [varchar](20) NOT NULL,
 CONSTRAINT [PK_DataSource] PRIMARY KEY CLUSTERED 
(
	[DataSourceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vwTagsList]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
/* ---------------------------------------------------------------------------
   2. Views: SensorName comes from DeviceSensor
--------------------------------------------------------------------------- 
 Django tag list (read only): same columns as before*/
CREATE VIEW dbo.vwTagsList
AS
SELECT        dbo.Tags.TagID, dbo.Tags.TagGUID, dbo.Tags.TagName, dbo.Tags.Description, dbo.Tags.EngUnit, dbo.Tags.SignalEngUnit, dbo.Tags.UpdatedDT, dbo.Tags.UpdatedBy, dbo.Tags.InstrumentTag, dbo.Tags.TotalStartDate, 
                         dbo.Tags.TotalTimeUnit, dbo.Tags.TotalSourceTagID, dbo.Tags.TotalizerType, dbo.Tags.RecordID, dbo.Tags.Status, dbo.Tags.ScanState, dbo.Tags.ExceptionPctSwitch, dbo.Tags.ExceptionPct, dbo.Tags.ExceptionVal, 
                         dbo.Tags.DeadbandPctSwitch, dbo.Tags.DeadBandPct, dbo.Tags.DeadBand, dbo.Tags.ArchiveRate, dbo.Tags.Notes, dbo.Tags.HighHighLimit, dbo.Tags.HighLimit, dbo.Tags.LowLimit, dbo.Tags.LowLowLimit, 
                         dbo.Tags.StepChange, dbo.Tags.DisplayDigits, dbo.Tags.Typical, dbo.Tags.Span, dbo.Tags.Zero, dbo.Tags.SignalToValueEq, dbo.Tags.Equation, dbo.Tags.TagType, dbo.DeviceSensor.SensorName, dbo.Tags.PushPull, 
                         dbo.Tags.DataType, dbo.Tags.DescriptionShort, dbo.DataSource.DataSourceName, dbo.Tags.DataSource, dbo.Tags.SensorID, dbo.DeviceSensor.DeviceID, dbo.Tags.DigitalSetID
FROM            dbo.Tags INNER JOIN
                         dbo.DataSource ON dbo.Tags.DataSource = dbo.DataSource.DataSourceID LEFT OUTER JOIN
                         dbo.DeviceSensor ON dbo.DeviceSensor.SensorID = dbo.Tags.SensorID
GO
/****** Object:  Table [dbo].[auth_group]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[auth_group](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](150) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [auth_group_name_a6ea08ec_uniq] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[auth_group_permissions]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[auth_group_permissions](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[group_id] [int] NOT NULL,
	[permission_id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [auth_group_permissions_group_id_permission_id_0cd325b0_uniq] UNIQUE NONCLUSTERED 
(
	[group_id] ASC,
	[permission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[auth_permission]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[auth_permission](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](255) NOT NULL,
	[content_type_id] [int] NOT NULL,
	[codename] [nvarchar](100) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [auth_permission_content_type_id_codename_01ab375a_uniq] UNIQUE NONCLUSTERED 
(
	[content_type_id] ASC,
	[codename] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ConfigEmail]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[ConfigEmail](
	[ID] [int] NOT NULL,
	[EmailFrom] [varchar](50) NULL,
	[EmailTo] [varchar](max) NULL,
	[SMSTo] [varchar](max) NULL,
	[SMTPServer] [varchar](50) NULL,
	[SMTPPort] [int] NULL,
	[SMTPUser] [varchar](50) NULL,
	[SMTPPassword] [varchar](100) NULL,
	[SubjectPrefix] [varchar](15) NULL,
	[EmailSubject] [varchar](400) NULL,
	[EmailMessage] [varchar](400) NULL,
	[SMSTopic] [varchar](140) NULL,
	[WatchDogFrequency] [int] NULL,
	[WatchDogModule] [bit] NULL,
	[WatchDogTag] [bit] NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_ConfigEmail] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ConfigMain]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[ConfigMain](
	[ID] [int] NOT NULL,
	[ClientName] [varchar](50) NULL,
	[ContactName] [varchar](50) NULL,
	[ContactPhone] [varchar](10) NULL,
	[ContactEmail] [varchar](50) NULL,
	[MaxTag] [int] NULL,
	[MaxModule] [int] NULL,
	[ClientTagPrefix] [varchar](5) NULL,
	[ReleaseDate] [date] NULL,
	[ReleaseVersion] [varchar](50) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_ConfigMain] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Contact]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[Contact](
	[ContactID] [int] IDENTITY(1,1) NOT NULL,
	[ContactName] [varchar](50) NULL,
	[ContactEmail] [varchar](50) NULL,
	[ContactSMS] [varchar](50) NULL,
	[SendErrorMail] [bit] NULL,
	[SMSProvider] [varchar](50) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_Contact] PRIMARY KEY CLUSTERED 
(
	[ContactID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ContactSMSProvider]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[ContactSMSProvider](
	[ProviderID] [int] IDENTITY(1,1) NOT NULL,
	[ProviderName] [varchar](50) NULL,
	[EmailExtension] [varchar](50) NULL,
 CONSTRAINT [PK_ContactSMSProvider] PRIMARY KEY CLUSTERED 
(
	[ProviderID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DataSourceInstance]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DataSourceInstance](
	[InstanceID] [int] IDENTITY(1,1) NOT NULL,
	[DataSourceID] [int] NOT NULL,
	[InstanceName] [nvarchar](100) NOT NULL,
	[Active] [int] NOT NULL,
	[ServiceName] [nvarchar](100) NULL,
	[Config] [nvarchar](max) NULL,
 CONSTRAINT [PK_DataSourceInstance] PRIMARY KEY CLUSTERED 
(
	[InstanceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DataType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DataType](
	[DataType] [varchar](10) NOT NULL,
 CONSTRAINT [Key6] PRIMARY KEY CLUSTERED 
(
	[DataType] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DataView]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DataView](
	[DataViewID] [int] IDENTITY(1,1) NOT NULL,
	[Name] [varchar](100) NULL,
	[OwnerName] [varchar](50) NULL,
	[CreatedDT] [datetime] NULL,
	[IsPublic] [bit] NULL,
	[IsReadOnly] [bit] NULL,
	[IsMultiAxis] [bit] NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_DataView] PRIMARY KEY CLUSTERED 
(
	[DataViewID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DataViewTag]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DataViewTag](
	[DataViewID] [int] NOT NULL,
	[TagID] [int] NOT NULL,
	[PenColor] [int] NULL,
	[PenMarker] [varchar](50) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_DataViewTag] PRIMARY KEY CLUSTERED 
(
	[DataViewID] ASC,
	[TagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Device]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[Device](
	[DeviceID] [int] NOT NULL,
	[Description] [varchar](50) NULL,
	[DeviceName] [varchar](50) NULL,
	[DeviceType] [varchar](30) NULL,
	[DeviceManufacturer] [varchar](100) NULL,
	[Active] [bit] NULL,
	[Status] [int] NULL,
	[IPAddress] [varchar](15) NULL,
	[MacAddress] [varchar](17) NULL,
	[LastAlive] [datetime] NULL,
	[LastAlert] [datetime] NULL,
	[ApprovedBy] [varchar](50) NULL,
	[ApprovedDT] [datetime] NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_Device] PRIMARY KEY CLUSTERED 
(
	[DeviceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DeviceType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DeviceType](
	[DeviceType] [varchar](50) NOT NULL,
 CONSTRAINT [PK_DeviceType] PRIMARY KEY CLUSTERED 
(
	[DeviceType] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DigitalSet]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DigitalSet](
	[DigitalSetID] [int] NOT NULL,
	[DigitalSetName] [varchar](50) NULL,
	[Protected] [bit] NULL,
 CONSTRAINT [PK_DigitalState] PRIMARY KEY CLUSTERED 
(
	[DigitalSetID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DigitalSetState]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[DigitalSetState](
	[DigitalSetID] [int] NOT NULL,
	[DigitalSetStateID] [int] NOT NULL,
	[DigitalSetStateName] [varchar](15) NULL,
	[DjangoKey] [int] IDENTITY(1,1) NOT NULL,
 CONSTRAINT [PK_DigitalStateSet] PRIMARY KEY CLUSTERED 
(
	[DigitalSetID] ASC,
	[DigitalSetStateID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[django_admin_log]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[django_admin_log](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[action_time] [datetime2](7) NOT NULL,
	[object_id] [nvarchar](max) NULL,
	[object_repr] [nvarchar](200) NOT NULL,
	[action_flag] [smallint] NOT NULL,
	[change_message] [nvarchar](max) NOT NULL,
	[content_type_id] [int] NULL,
	[user_id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[django_content_type]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[django_content_type](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[app_label] [nvarchar](100) NOT NULL,
	[model] [nvarchar](100) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [django_content_type_app_label_model_76bd3d3b_uniq] UNIQUE NONCLUSTERED 
(
	[app_label] ASC,
	[model] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[django_migrations]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[django_migrations](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[app] [nvarchar](255) NOT NULL,
	[name] [nvarchar](255) NOT NULL,
	[applied] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[django_session]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[django_session](
	[session_key] [nvarchar](40) NOT NULL,
	[session_data] [nvarchar](max) NOT NULL,
	[expire_date] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[session_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[MessageLog]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[MessageLog](
	[MessageID] [int] IDENTITY(1,1) NOT NULL,
	[TimeStamp] [datetime] NOT NULL,
	[MessageLog] [varchar](max) NOT NULL,
	[MessageCode] [int] NULL,
	[AppName] [varchar](50) NULL,
 CONSTRAINT [PK_MessageLog] PRIMARY KEY CLUSTERED 
(
	[MessageID] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[MessageProgram]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[MessageProgram](
	[ProgrammID] [int] NOT NULL,
	[ProgramName] [varchar](50) NULL,
 CONSTRAINT [PK_MessageProgram] PRIMARY KEY CLUSTERED 
(
	[ProgrammID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[MessageType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[MessageType](
	[MessageCode] [int] NOT NULL,
	[Description] [varchar](50) NULL,
 CONSTRAINT [PK_MessageType] PRIMARY KEY CLUSTERED 
(
	[MessageCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Notification]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[Notification](
	[NotificationID] [int] IDENTITY(1,1) NOT NULL,
	[NotificationName] [varchar](50) NULL,
	[Active] [bit] NOT NULL,
	[Description] [varchar](100) NULL,
	[Priority] [int] NULL,
	[EmailSubject] [varchar](100) NULL,
	[EmailMessage] [varchar](max) NULL,
	[SMSTopic] [varchar](50) NULL,
	[Notes] [varchar](250) NULL,
	[Frequency] [int] NULL,
	[FrequencyUnit] [varchar](10) NULL,
	[Resend] [bit] NULL,
	[Delay] [int] NULL,
	[Status] [int] NULL,
	[NextCheck] [datetime] NULL,
	[SentOnce] [bit] NULL,
	[OnRaiseExec] [varchar](50) NULL,
	[OnEndExec] [varchar](50) NULL,
	[EventCode] [int] NULL,
	[OtherID] [int] NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_Notification] PRIMARY KEY CLUSTERED 
(
	[NotificationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[NotificationCondition]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[NotificationCondition](
	[NotificationID] [int] NOT NULL,
	[ConditionID] [int] NOT NULL,
	[Active] [bit] NULL,
	[ConditionName] [varchar](50) NULL,
	[ConditionTag] [varchar](50) NULL,
	[ConditionOperator] [varchar](5) NULL,
	[ConditionValue] [varchar](50) NULL,
	[ChainOperator] [varchar](5) NULL,
	[Notes] [varchar](250) NULL,
	[RecordID] [int] IDENTITY(1,1) NOT NULL,
	[TagID] [int] NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PKey_NotificationCondition] PRIMARY KEY CLUSTERED 
(
	[NotificationID] ASC,
	[ConditionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[NotificationContact]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[NotificationContact](
	[NotificationID] [int] NOT NULL,
	[ContactID] [int] NOT NULL,
	[Notes] [varchar](max) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_NotificationContact] PRIMARY KEY CLUSTERED 
(
	[NotificationID] ASC,
	[ContactID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[NotificationPriority]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[NotificationPriority](
	[PriorityID] [int] NOT NULL,
	[NotificationPriority] [varchar](30) NOT NULL,
 CONSTRAINT [PK_NotificationPriority] PRIMARY KEY CLUSTERED 
(
	[PriorityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ParameterType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[ParameterType](
	[ParameterType] [int] NOT NULL,
	[ParamTypeDescription] [varchar](50) NOT NULL,
	[Active] [bit] NOT NULL,
 CONSTRAINT [PK_ParameterType] PRIMARY KEY CLUSTERED 
(
	[ParameterType] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[scadmin_scuser]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[scadmin_scuser](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[password] [nvarchar](128) NOT NULL,
	[last_login] [datetime2](7) NULL,
	[is_superuser] [bit] NOT NULL,
	[username] [nvarchar](150) NOT NULL,
	[first_name] [nvarchar](30) NOT NULL,
	[last_name] [nvarchar](150) NOT NULL,
	[email] [nvarchar](254) NOT NULL,
	[is_staff] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[date_joined] [datetime2](7) NOT NULL,
	[ConfigAccess] [bit] NOT NULL,
	[Notes] [nvarchar](max) NULL,
	[ReadAccess] [bit] NOT NULL,
	[WriteAccess] [bit] NOT NULL,
	[MaestrEauAccess] [bit] NOT NULL,
	[Language] [nvarchar](10) NOT NULL,
 CONSTRAINT [PK__scadmin___3213E83FC1B507CC] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ__scadmin___F3DBC5727D93BE56] UNIQUE NONCLUSTERED 
(
	[username] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[scadmin_scuser_groups]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[scadmin_scuser_groups](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[scuser_id] [int] NOT NULL,
	[group_id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [scadmin_scuser_groups_scuser_id_group_id_742aa3d3_uniq] UNIQUE NONCLUSTERED 
(
	[scuser_id] ASC,
	[group_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[scadmin_scuser_user_permissions]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[scadmin_scuser_user_permissions](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[scuser_id] [int] NOT NULL,
	[permission_id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [scadmin_scuser_user_permissions_scuser_id_permission_id_ff81784c_uniq] UNIQUE NONCLUSTERED 
(
	[scuser_id] ASC,
	[permission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[SensorType]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[SensorType](
	[SensorType] [varchar](30) NOT NULL,
	[DeviceType] [varchar](10) NOT NULL,
	[DeviceName] [varchar](50) NULL,
	[ProductName] [varchar](50) NULL,
	[IsControl] [bit] NULL,
	[IsDataCollect] [bit] NULL,
	[PropertySuffix] [varchar](50) NULL,
	[ValueName] [varchar](20) NULL,
	[NbrOfOutput] [int] NULL,
	[Unit] [varchar](30) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_SensorType] PRIMARY KEY CLUSTERED 
(
	[SensorType] ASC,
	[DeviceType] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[TagGroup]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagGroup](
	[GroupID] [int] IDENTITY(1,1) NOT NULL,
	[Name] [varchar](50) NULL,
 CONSTRAINT [PK_TagGroup] PRIMARY KEY CLUSTERED 
(
	[GroupID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[TagPythonMathFunction]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagPythonMathFunction](
	[FunctionID] [int] NOT NULL,
	[MathFunction] [varchar](50) NULL,
	[Description] [varchar](100) NULL,
	[Arguments] [varchar](100) NULL,
 CONSTRAINT [PK_TagPythonMathFunction] PRIMARY KEY CLUSTERED 
(
	[FunctionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[TagStandardCalcLib]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TagStandardCalcLib](
	[FunctionID] [int] NOT NULL,
	[Description] [varchar](100) NULL,
	[MathFunctions] [varchar](50) NULL,
	[Arguments] [varchar](100) NULL,
 CONSTRAINT [PK_TagStandardFunction] PRIMARY KEY CLUSTERED 
(
	[FunctionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[TextLib]    Script Date: 2026-12-14 8:26:31 PM ******/
SET ANSI_NULLS ON
GO
CREATE TABLE [dbo].[TextLib](
	[ID] [int] NOT NULL,
	[txtEN] [varchar](100) NULL,
	[txtFR] [varchar](100) NULL,
	[txtSP] [varchar](100) NULL,
	[UpdatedBy] [varchar](50) NULL,
	[UpdatedDT] [datetime] NULL,
 CONSTRAINT [PK_TextList] PRIMARY KEY CLUSTERED 
(
	[ID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Index [auth_group_permissions_group_id_b120cbf9]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [auth_group_permissions_group_id_b120cbf9] ON [dbo].[auth_group_permissions]
(
	[group_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [auth_group_permissions_permission_id_84c5c92e]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [auth_group_permissions_permission_id_84c5c92e] ON [dbo].[auth_group_permissions]
(
	[permission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [auth_permission_content_type_id_2f476e4b]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [auth_permission_content_type_id_2f476e4b] ON [dbo].[auth_permission]
(
	[content_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_DeviceSensor_SensorID]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_DeviceSensor_SensorID] ON [dbo].[DeviceSensor]
(
	[SensorID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [django_admin_log_content_type_id_c4bce8eb]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [django_admin_log_content_type_id_c4bce8eb] ON [dbo].[django_admin_log]
(
	[content_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [django_admin_log_user_id_c564eba6]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [django_admin_log_user_id_c564eba6] ON [dbo].[django_admin_log]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [django_session_expire_date_a5c62663]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [django_session_expire_date_a5c62663] ON [dbo].[django_session]
(
	[expire_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [NonClusteredIndex-20150526-111943]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [NonClusteredIndex-20150526-111943] ON [dbo].[MessageLog]
(
	[TimeStamp] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [scadmin_scuser_groups_group_id_caa173ec]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [scadmin_scuser_groups_group_id_caa173ec] ON [dbo].[scadmin_scuser_groups]
(
	[group_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [scadmin_scuser_groups_scuser_id_5163806e]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [scadmin_scuser_groups_scuser_id_5163806e] ON [dbo].[scadmin_scuser_groups]
(
	[scuser_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [scadmin_scuser_user_permissions_permission_id_c334674a]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [scadmin_scuser_user_permissions_permission_id_c334674a] ON [dbo].[scadmin_scuser_user_permissions]
(
	[permission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [scadmin_scuser_user_permissions_scuser_id_b36a8d90]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [scadmin_scuser_user_permissions_scuser_id_b36a8d90] ON [dbo].[scadmin_scuser_user_permissions]
(
	[scuser_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IdxTagID]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [IdxTagID] ON [dbo].[TagData]
(
	[TagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IdxTimestamp]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [IdxTimestamp] ON [dbo].[TagData]
(
	[TimeStamp] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
/****** Object:  Index [IDX_TagName]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE UNIQUE NONCLUSTERED INDEX [IDX_TagName] ON [dbo].[Tags]
(
	[TagName] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Tags_SensorID]    Script Date: 2026-12-14 8:26:31 PM ******/
CREATE NONCLUSTERED INDEX [IX_Tags_SensorID] ON [dbo].[Tags]
(
	[SensorID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [dbo].[ConfigMain] ADD  CONSTRAINT [DF_ConfigMain_MaxTag]  DEFAULT ((100)) FOR [MaxTag]
GO
ALTER TABLE [dbo].[ConfigMain] ADD  CONSTRAINT [DF_ConfigMain_MaxModule]  DEFAULT ((10)) FOR [MaxModule]
GO
ALTER TABLE [dbo].[ConfigMain] ADD  CONSTRAINT [DF_ConfigMain_ClientTagPrefix]  DEFAULT ('SC') FOR [ClientTagPrefix]
GO
ALTER TABLE [dbo].[Contact] ADD  CONSTRAINT [DF_Contact_SendErrorMail]  DEFAULT ((0)) FOR [SendErrorMail]
GO
ALTER TABLE [dbo].[DataSourceInstance] ADD  CONSTRAINT [DF__DataSourc__Activ__3493CFA7]  DEFAULT ((0)) FOR [Active]
GO
ALTER TABLE [dbo].[DataView] ADD  CONSTRAINT [DF_DataView_IsPublic]  DEFAULT ((0)) FOR [IsPublic]
GO
ALTER TABLE [dbo].[DataView] ADD  CONSTRAINT [DF_DataView_IsReadOnly]  DEFAULT ((0)) FOR [IsReadOnly]
GO
ALTER TABLE [dbo].[DataView] ADD  CONSTRAINT [DF_DataView_IsMultiAxis]  DEFAULT ((0)) FOR [IsMultiAxis]
GO
ALTER TABLE [dbo].[Device] ADD  CONSTRAINT [DF_Device_Active]  DEFAULT ((0)) FOR [Active]
GO
ALTER TABLE [dbo].[Device] ADD  CONSTRAINT [DF_Device_Status]  DEFAULT ((0)) FOR [Status]
GO
ALTER TABLE [dbo].[DigitalSet] ADD  CONSTRAINT [DF_DigitalState_Protected]  DEFAULT ((0)) FOR [Protected]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_Duration_1]  DEFAULT ((0)) FOR [Duration]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_DurationStr]  DEFAULT ('00:00') FOR [DurationStr]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_StatusCode]  DEFAULT ((0)) FOR [StatusCode]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_NotificationID]  DEFAULT ((0)) FOR [NotificationID]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_OtherID]  DEFAULT ((0)) FOR [OtherID]
GO
ALTER TABLE [dbo].[EventViewer] ADD  CONSTRAINT [DF_EventViewer_Active]  DEFAULT ((1)) FOR [Active]
GO
ALTER TABLE [dbo].[MessageLog] ADD  CONSTRAINT [DF_MessageLog_Type]  DEFAULT ((1)) FOR [MessageCode]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Active]  DEFAULT ((0)) FOR [Active]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Priority]  DEFAULT ((3)) FOR [Priority]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Resend]  DEFAULT ((0)) FOR [Resend]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Delay]  DEFAULT ((0)) FOR [Delay]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_Status]  DEFAULT ((0)) FOR [Status]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_NextCheck]  DEFAULT ((0)) FOR [NextCheck]
GO
ALTER TABLE [dbo].[Notification] ADD  CONSTRAINT [DF_Notification_SentOnce]  DEFAULT ((0)) FOR [SentOnce]
GO
ALTER TABLE [dbo].[NotificationCondition] ADD  CONSTRAINT [CDF_NotificationCondition_Active]  DEFAULT ((0)) FOR [Active]
GO
ALTER TABLE [dbo].[ParameterType] ADD  CONSTRAINT [DF_ParameterType_Active]  DEFAULT ((1)) FOR [Active]
GO
ALTER TABLE [dbo].[scadmin_scuser] ADD  CONSTRAINT [DF_scadmin_scuser_Language]  DEFAULT ('en') FOR [Language]
GO
ALTER TABLE [dbo].[TagData] ADD  CONSTRAINT [DF_TagData_RecID]  DEFAULT (newid()) FOR [RecID]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_TagGUID]  DEFAULT (newid()) FOR [TagGUID]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DataType]  DEFAULT ('FLOAT32') FOR [DataType]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DigitalSet]  DEFAULT (NULL) FOR [DigitalSetID]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_PushPull]  DEFAULT ((0)) FOR [PushPull]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DisplayDigits]  DEFAULT ((1)) FOR [DisplayDigits]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_StepChange]  DEFAULT ((0)) FOR [StepChange]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_ArchiveRate]  DEFAULT ((300)) FOR [ArchiveRate]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_ScanRate]  DEFAULT ((1)) FOR [ScanRate]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DeadBand]  DEFAULT ((0)) FOR [DeadBand]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DeadBandPct]  DEFAULT ((0)) FOR [DeadBandPct]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_DeadbandPctSwitch]  DEFAULT ((0)) FOR [DeadbandPctSwitch]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_Exception]  DEFAULT ((0)) FOR [ExceptionVal]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_ExceptionPct]  DEFAULT ((0)) FOR [ExceptionPct]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_ExceptionPctSwith]  DEFAULT ((0)) FOR [ExceptionPctSwitch]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_ScanState]  DEFAULT ((1)) FOR [ScanState]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_Status]  DEFAULT ((0)) FOR [Status]
GO
ALTER TABLE [dbo].[Tags] ADD  CONSTRAINT [DF_Tags_TotalizerType]  DEFAULT ((0)) FOR [TotalizerType]
GO
ALTER TABLE [dbo].[TagSnapshot] ADD  CONSTRAINT [DF_TagSnapshot_ArchiveRate]  DEFAULT ((30)) FOR [ArchiveRate]
GO
ALTER TABLE [dbo].[TagSnapshot] ADD  CONSTRAINT [DF_TagSnapshot_NextArchive]  DEFAULT (getdate()) FOR [NextArchive]
GO
ALTER TABLE [dbo].[TagSnapshot] ADD  CONSTRAINT [DF_TagSnapshot_StepChange]  DEFAULT ((0)) FOR [StepChange]
GO
ALTER TABLE [dbo].[auth_group_permissions]  WITH CHECK ADD  CONSTRAINT [auth_group_permissions_group_id_b120cbf9_fk_auth_group_id] FOREIGN KEY([group_id])
REFERENCES [dbo].[auth_group] ([id])
GO
ALTER TABLE [dbo].[auth_group_permissions] CHECK CONSTRAINT [auth_group_permissions_group_id_b120cbf9_fk_auth_group_id]
GO
ALTER TABLE [dbo].[auth_group_permissions]  WITH CHECK ADD  CONSTRAINT [auth_group_permissions_permission_id_84c5c92e_fk_auth_permission_id] FOREIGN KEY([permission_id])
REFERENCES [dbo].[auth_permission] ([id])
GO
ALTER TABLE [dbo].[auth_group_permissions] CHECK CONSTRAINT [auth_group_permissions_permission_id_84c5c92e_fk_auth_permission_id]
GO
ALTER TABLE [dbo].[auth_permission]  WITH CHECK ADD  CONSTRAINT [auth_permission_content_type_id_2f476e4b_fk_django_content_type_id] FOREIGN KEY([content_type_id])
REFERENCES [dbo].[django_content_type] ([id])
GO
ALTER TABLE [dbo].[auth_permission] CHECK CONSTRAINT [auth_permission_content_type_id_2f476e4b_fk_django_content_type_id]
GO
ALTER TABLE [dbo].[DataSourceInstance]  WITH CHECK ADD  CONSTRAINT [FK_DataSourceInstance_DataSource] FOREIGN KEY([DataSourceID])
REFERENCES [dbo].[DataSource] ([DataSourceID])
GO
ALTER TABLE [dbo].[DataSourceInstance] CHECK CONSTRAINT [FK_DataSourceInstance_DataSource]
GO
ALTER TABLE [dbo].[django_admin_log]  WITH CHECK ADD  CONSTRAINT [django_admin_log_content_type_id_c4bce8eb_fk_django_content_type_id] FOREIGN KEY([content_type_id])
REFERENCES [dbo].[django_content_type] ([id])
GO
ALTER TABLE [dbo].[django_admin_log] CHECK CONSTRAINT [django_admin_log_content_type_id_c4bce8eb_fk_django_content_type_id]
GO
ALTER TABLE [dbo].[django_admin_log]  WITH CHECK ADD  CONSTRAINT [django_admin_log_user_id_c564eba6_fk_scadmin_scuser_id] FOREIGN KEY([user_id])
REFERENCES [dbo].[scadmin_scuser] ([id])
GO
ALTER TABLE [dbo].[django_admin_log] CHECK CONSTRAINT [django_admin_log_user_id_c564eba6_fk_scadmin_scuser_id]
GO
ALTER TABLE [dbo].[scadmin_scuser_groups]  WITH CHECK ADD  CONSTRAINT [scadmin_scuser_groups_group_id_caa173ec_fk_auth_group_id] FOREIGN KEY([group_id])
REFERENCES [dbo].[auth_group] ([id])
GO
ALTER TABLE [dbo].[scadmin_scuser_groups] CHECK CONSTRAINT [scadmin_scuser_groups_group_id_caa173ec_fk_auth_group_id]
GO
ALTER TABLE [dbo].[scadmin_scuser_groups]  WITH CHECK ADD  CONSTRAINT [scadmin_scuser_groups_scuser_id_5163806e_fk_scadmin_scuser_id] FOREIGN KEY([scuser_id])
REFERENCES [dbo].[scadmin_scuser] ([id])
GO
ALTER TABLE [dbo].[scadmin_scuser_groups] CHECK CONSTRAINT [scadmin_scuser_groups_scuser_id_5163806e_fk_scadmin_scuser_id]
GO
ALTER TABLE [dbo].[scadmin_scuser_user_permissions]  WITH CHECK ADD  CONSTRAINT [scadmin_scuser_user_permissions_permission_id_c334674a_fk_auth_permission_id] FOREIGN KEY([permission_id])
REFERENCES [dbo].[auth_permission] ([id])
GO
ALTER TABLE [dbo].[scadmin_scuser_user_permissions] CHECK CONSTRAINT [scadmin_scuser_user_permissions_permission_id_c334674a_fk_auth_permission_id]
GO
ALTER TABLE [dbo].[scadmin_scuser_user_permissions]  WITH CHECK ADD  CONSTRAINT [scadmin_scuser_user_permissions_scuser_id_b36a8d90_fk_scadmin_scuser_id] FOREIGN KEY([scuser_id])
REFERENCES [dbo].[scadmin_scuser] ([id])
GO
ALTER TABLE [dbo].[scadmin_scuser_user_permissions] CHECK CONSTRAINT [scadmin_scuser_user_permissions_scuser_id_b36a8d90_fk_scadmin_scuser_id]
GO
ALTER TABLE [dbo].[Tags]  WITH CHECK ADD  CONSTRAINT [FK_Tags_DataSource] FOREIGN KEY([DataSource])
REFERENCES [dbo].[DataSource] ([DataSourceID])
ON UPDATE CASCADE
GO
ALTER TABLE [dbo].[Tags] CHECK CONSTRAINT [FK_Tags_DataSource]
GO
ALTER TABLE [dbo].[Tags]  WITH CHECK ADD  CONSTRAINT [FK_Tags_DeviceSensor] FOREIGN KEY([SensorID])
REFERENCES [dbo].[DeviceSensor] ([SensorID])
GO
ALTER TABLE [dbo].[Tags] CHECK CONSTRAINT [FK_Tags_DeviceSensor]
GO
ALTER TABLE [dbo].[django_admin_log]  WITH CHECK ADD  CONSTRAINT [django_admin_log_action_flag_a8637d59_check] CHECK  (([action_flag]>=(0)))
GO
ALTER TABLE [dbo].[django_admin_log] CHECK CONSTRAINT [django_admin_log_action_flag_a8637d59_check]
GO
