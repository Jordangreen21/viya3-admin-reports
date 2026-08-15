/* Adapted from Content_Cleanup/pull_ModelStudio_Projects.sas (Jordangreen21/viya3-admin-reports).
   The original pulls Model Studio projects from a live SAS Viya 3.x REST API via
   PROC HTTP (oauth_bearer=sas_services) and parses the JSON response with the JSON
   libname engine. That live call can't run outside a Viya environment, so this bundle
   swaps the PROC HTTP + libname-json step for a small mock dataset shaped like the
   "items" collection the /analyticsGateway/projects endpoint returns (same columns
   the original reads: id, name, createdBy, creationTimeStamp, modifiedTimeStamp,
   dataLabel, projectType). The projectID construction and the scan()-based split of
   dataLabel into library/tableName are unmodified from the original script. */

/* Mocked substitute for: proc http ... url="&BASE_URI/analyticsGateway/projects?limit=9999";
                            libname rptFile json; */
data rptFile_items;
	length id $ 100 name $ 100 createdBy $ 40 creationTimeStamp $ 24 modifiedTimeStamp $ 24
	       dataLabel $ 60 projectType $ 24;
	input id $ name $ createdBy $ creationTimeStamp $ modifiedTimeStamp $ dataLabel $ projectType $;
	datalines;
p001 Churn_Model jgreen 2021-01-20T08:00:00Z 2021-02-14T09:15:00Z cleanup.churn_train supervised
p002 Fraud_Detect opsuser 2021-03-05T13:22:00Z 2021-03-05T13:22:00Z cleanup.fraud_scored supervised
p003 Segment_Cluster jgreen 2021-05-01T10:10:00Z 2021-05-30T16:40:00Z sasdata.customer_seg unsupervised
;
run;

/* --- unmodified logic from pull_ModelStudio_Projects.sas below (source substituted above) --- */

%let fullpath=/SAS Content/;
option nonotes;

data ds_projects (keep=projectID id name createdBy creationTimeStamp modifiedTimeStamp
			  dataLabel library tableName projectType
			  rename=(modifiedTimeStamp= lastModifiedDate creationTimeStamp=createdDate projectType=type));
	length projectID $ 70 library $ 24 tableName $ 96;
	set rptFile_items;
	projectID = '/analyticsGateway/projects/'||id;
	library = scan(datalabel, 1, '.');
	tableName = scan(dataLabel, 2, '.');
run;

data cleanup_modelStudioContent;
	set ds_projects;
run;

proc print data=cleanup_modelStudioContent;
run;
