/* Adapted from Content_Cleanup/Export_Content.sas (Jordangreen21/viya3-admin-reports).
   The full original script builds a JSON export-job request, POSTs it to a live SAS
   Viya 3.x REST API (oauth_bearer=sas_services), polls the job until it completes, and
   streams the resulting package back through a filesrvc FILENAME. Everything past the
   request-body construction requires a live Viya server and a SAS Job Execution Service
   context (&SYS_JES_JOB_URI), so this bundle isolates the one piece that's pure DATA
   step logic: the JSON string assembly for the export request body, unmodified from
   the original (same cats()/quote() construction of {"name":..., "items":[...],
   "options":{"includeRules":true}}). Two representative macro variables stand in for
   the &contentName / &contentUri values the caller would normally supply. */

/* Substitutes for the caller-supplied macro variables the original job expects. */
%let contentName = Quarterly_Sales_Report;
%let contentUri = /reports/reports/a1b2c3;

/* --- unmodified logic from Export_Content.sas below --- */

data test;
	length json $ 1000;

	json=cats('{"name":', quote(strip("&contentName")),
	', "items":[', quote(strip("&contentUri")),
			'], "options":{"includeRules":true}', '}');

	put json;
run;

proc print data=test;
run;
