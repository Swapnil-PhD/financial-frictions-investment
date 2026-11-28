/*
  Download the Compustat fields used by this project.

  Run this program inside the WRDS SAS environment. The output remains on
  WRDS until the authorized user downloads it to a secure private location.
  Do not commit the extract or any converted version to Git.
*/

%let first_year = 1958;
%let last_year  = 2018;

data work.compustat_raw;
    set comp.funda(
        keep = gvkey conm tic datadate fyear fyr fic final indfmt datafmt
               popsrc consol sic at aqc ppent emp capx sale oibdp intpn txt
               nopi spi prcc_c csho dt
    );

    where &first_year <= fyear <= &last_year
      and fic     = 'USA'
      and final   = 'Y'
      and indfmt  = 'INDL'
      and datafmt = 'STD'
      and popsrc  = 'D'
      and consol  = 'C';

    /* The original Stata workflow calls capital expenditure capxv. */
    capxv = capx;
    drop capx;
run;

proc sort data=work.compustat_raw nodupkey;
    by gvkey fyear datadate;
run;

proc contents data=work.compustat_raw;
run;

proc export data=work.compustat_raw
    outfile="compustat_raw.csv"
    dbms=csv
    replace;
run;

/*
  After downloading the CSV, import it into Stata and save it locally as:
      data_private/raw/compustat_raw.dta

  Review the WRDS query log, field definitions, and institutional license
  before using or retaining the extract.
*/
