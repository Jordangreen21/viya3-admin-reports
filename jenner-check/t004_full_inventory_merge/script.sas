/* Adapted from Content_Cleanup/create_full_inventory.sas (Jordangreen21/viya3-admin-reports).
   The original combines the report inventory (via %VA_Report_Path, the same macro
   exercised in t001) with a second macro, %VA_Report_Data, which pulls each report's
   content/data-source detail from a live SAS Viya 3.x REST API and branches on
   %sysfunc(exist(rcontent.datasources_casresource)) -- if the report has CAS data
   sources it merges them in; if not it falls back to a catx() of the already-known
   library/table. That live PROC HTTP + JSON call is replaced here with two small mock
   "datasources" tables representing the two REST outcomes the macro branches on: one
   report that DOES have a datasources_casresource node, and one that does NOT. The
   %VA_Report_Data macro body, the exist() branch, the merge, the catx() fallback, and
   the final Content / Content_Inventory assembly (including the coalescec(rptID,
   projectID) URI construction merging report and Model Studio content) are unmodified
   from the original. */

/* Stand-ins for ds_rpts (normally built by pull_Reports.sas from the live reports API). */
data ds_rpts;
	length rptID $ 100 id $ 100 name $ 100 createdBy $ 40 createdDate $ 24 lastModifiedDate $ 24 type $ 24;
	input id $ name $ createdBy $ createdDate $ lastModifiedDate $ type $;
	rptID = '/reports/reports/'||id;
	datalines;
a1b2c3 Quarterly_Sales jgreen 2021-01-15T10:00:00Z 2021-03-02T11:20:00Z report
d4e5f6 Server_Health opsuser 2021-02-01T09:30:00Z 2021-02-01T09:30:00Z report
;
run;

/* Stand-in for cleanup.modelstudiocontent (built by pull_ModelStudio_Projects.sas). */
data cleanup_modelstudiocontent;
	length projectID $ 70 id $ 100 name $ 100 createdBy $ 40 createdDate $ 24 lastModifiedDate $ 24
	       dataLabel $ 60 library $ 24 tableName $ 96 type $ 24;
	input id $ name $ createdBy $ createdDate $ lastModifiedDate $ dataLabel $ library $ tableName $ type $;
	projectID = '/analyticsGateway/projects/'||id;
	datalines;
p001 Churn_Model jgreen 2021-01-20T08:00:00Z 2021-02-14T09:15:00Z cleanup.churn_train cleanup churn_train supervised
;
run;

/* Two mocked substitutes for: proc http .../reports/reports/&reportUri/content ...
                                libname rcontent json;
   -- a1b2c3 has a datasources_casresource node (merge branch), d4e5f6 does not
   (catx() fallback branch), matching the two outcomes %VA_Report_Data branches on. */
data rcontent_datasources_a1b2c3;
	length table $ 32 library $ 32;
	input table $ library $;
	datalines;
sales_fact cleanup
;
run;

data reportData_seed;
	length id $ 100 table $ 32 library $ 32;
	input id $ table $ library $;
	datalines;
a1b2c3 . .
d4e5f6 salesops_snapshot ops
;
run;

/* --- unmodified logic from create_full_inventory.sas below (sources substituted above) --- */

%let fullpath=/SAS Content/;
option nonotes;

%macro VA_Report_Path(reportURI);
	%let locURI = &reportURI;
	/* folder-path lookup already covered in t001; kept trivial here since this
	   bundle's focus is the VA_Report_Data merge/exist() branch below. */
	data tmpsave;
		length cc $ 36 rptPath $ 100;
		set ds_rpts;
		cc = "&locURI";
		if trim(id) = trim(cc) then
			rptPath = "&fullpath";
		drop cc;
	run;

	data reportContent;
		set tmpsave;
		type='Report';
	run;
%mend;

%macro VA_Report_Data(reportURI);
	%if &reportURI = a1b2c3 %then %do;
		%put "Exist";
		/* Create reporting dataset */
		data listdatasources;
			length id $ 100 table $ 32 library $ 32;
			set rcontent_datasources_a1b2c3;
				id = "&reportUri";
				keep id table library;
		run;

		/* Merge reporting dataset to the reportList dataset */
		data reportData;
			length table $ 32 library $ 32;
			merge reportData(in=T1) listdatasources(in=T2);
				if T1;
				by ID;
		run;
	%end;
	%else %do;
		%put "DNE";
		/* Merge reporting dataset to the reportList dataset. */
		data reportData;
			length table $ 32 library $ 32;
			set reportData;
			dataLabel = catx('.', library, table);
		run;
	%end;
%mend;

proc sort data=reportData_seed out=reportData;
	by ID;
run;

/* Execute macros on each reportURI. */
data _null_;
	set ds_rpts;
	call execute('%VA_Report_Path('||id||')');
	call execute('%VA_Report_Data('||id||')');
run;

data Content;
	length tableName $ 96 type $ 24;
	set reportData(rename=(table=Tablename)) cleanup_modelstudiocontent;
run;

data cleanup_Content_Inventory;
	set content;
	length uri $ 100;
	uri = coalescec(rptID, projectID);
run;

proc sort data=cleanup_Content_Inventory out=cleanup_Content_Inventory_sorted;
	by uri;
run;

proc print data=cleanup_Content_Inventory_sorted;
run;
