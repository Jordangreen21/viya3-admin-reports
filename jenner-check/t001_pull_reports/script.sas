/* Adapted from Content_Cleanup/pull_Reports.sas (Jordangreen21/viya3-admin-reports).
   The original pulls the report collection from a live SAS Viya 3.x REST API via
   PROC HTTP (oauth_bearer=sas_services) and parses the JSON response with the JSON
   libname engine. That live call can't run outside a Viya environment, so this bundle
   swaps the PROC HTTP + libname-json step for a small mock dataset shaped exactly like
   the "items" collection the REST endpoint returns (same columns pull_Reports.sas
   reads: id, name, createdBy, creationTimeStamp, modifiedTimeStamp, type). Everything
   downstream — the rptID construction, the %VA_Report_Path macro (folder-path lookup
   via PROC SQL + resolve()), the call execute() driver, and the final PROC SORT — is
   unmodified from the original script. */

/* Mocked substitute for: proc http ... url="&BASE_URI/reports/reports?limit=9999";
                            libname rptFile json; */
data rptFile_items;
	length id $ 100 name $ 100 createdBy $ 40 creationTimeStamp $ 24 modifiedTimeStamp $ 24 type $ 24;
	input id $ name $ createdBy $ creationTimeStamp $ modifiedTimeStamp $ type $;
	datalines;
a1b2c3 Quarterly_Sales jgreen 2021-01-15T10:00:00Z 2021-03-02T11:20:00Z report
d4e5f6 Server_Health opsuser 2021-02-01T09:30:00Z 2021-02-01T09:30:00Z report
g7h8i9 User_Audit jgreen 2021-04-11T14:05:00Z 2021-06-19T08:45:00Z report
;
run;

/* Mocked substitute for: proc http ... url=".../folders/ancestors?childUri=..."
                            libname fldFile json; -- one small ancestors table per
   report id, reused by the %VA_Report_Path macro below via a lookup. */
data fldFile_ancestors_all;
	length id $ 100 name $ 40;
	input id $ ordinal_ancestors name $;
	datalines;
a1b2c3 1 Sales
a1b2c3 2 Quarterly
d4e5f6 1 Ops
d4e5f6 2 Monitoring
g7h8i9 1 Governance
g7h8i9 2 Audits
;
run;

/* --- unmodified logic from pull_Reports.sas below (source substituted above) --- */

%let fullpath=/SAS Content/;
option nonotes;

data ds_rpts (keep=rptID id name createdBy creationTimeStamp modifiedTimeStamp type
			  rename=(modifiedTimeStamp=lastModifiedDate creationTimeStamp=createdDate));
	length rptID $ 100 id $ 100 rptPath $ 100;
	set rptFile_items;
	rptID = '/reports/reports/'||id;
run;

/* Macro to pull folder path for input reportURI. */
%macro VA_Report_Path(reportURI);
	%let locURI = &reportURI;

	data fldFile_ancestors;
		set fldFile_ancestors_all;
		where id = "&locURI";
	run;

	proc sql noprint;
		select name into :fldname separated by '/'
		from fldFile_ancestors
		order by ordinal_ancestors desc;
	quit;

	data tmpsave;
		length cc $ 36;
		set ds_rpts;
		cc = "&locURI";
		if trim(id) = trim(cc) then
			rptPath=resolve('&fullpath.&fldname.');
		drop cc;
	run;

	data reportContent;
		set tmpsave;
		type='Report';
	run;

%mend;

/* Execute macro on each reportURI. */
data _null_;
	set ds_rpts;
	call execute('%VA_Report_Path('||id||')');
run;

proc sort data=reportContent out=cleanup_reportContent;
	by ID;
run;

proc print data=cleanup_reportContent;
run;
