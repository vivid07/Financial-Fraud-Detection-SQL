select *
from bank.transactions;

-- DATA CLEANING IS THE NEXT STEP 
-- 1. detecting recursive fraudalent transactions , means repetitive wrong transactions through chain of one account to another 
# here in order to identify the fraudkent chain , in sql we use recursive cte , where data is connected step by step , one row leads to another 

#what this query is trying to do is to track chains of fraud transactions , 
#firstly we have return a base query that will track the first fraud transaction thatwill serve as the base for further continuining transactions 
#with recursive fraud_chain  as() -> this is the initiations of writing a recursive cte 
# now for the base query we will deal with few out of all the columns which are necesaary 
# select nameOrig as this is the orignal means first acc termed as the initial account and then we need the next account where the amount is transffered 
#nextdest is that account namead as the next account 
#next in how many steps , we are counting the steps of the transactions , and what amount transfered 
# from transactions table all these valuesare taken and then here we added a condition that will specify the fraud values 
# where isFraud value is 1 and then type is transfer 

#after this we did the recursions using this union all and then seleceted the required entities from the join of this base condition and new entities of the transaction table 
#we are doing union all to comibine the base condition with the next recursive ones 

#we are selecting fc.initial acc and then from the transaction table we are taking the destination acc and then t.step and t.amount
#from frauad_chain as fc , join transactions as t on fc.next_acc = t.nameorig and fc.step<t.step , this will prevent it to go into continous loop 
#and then we specify the conditions as where t.isfraud = 1 and t.type is transfer 
# then WE SELECT EVERYTHING FROM FRAUD CHAIN 

WITH RECURSIVE fraud_chain AS (
  SELECT
    nameOrig AS initial_acc,
    nameDest AS next_acc,
    step,
    amount,
    1 AS depth
  FROM transactions
  WHERE isfraud = 1
    AND type = 'TRANSFER'



UNION ALL 
select fc.initial_acc,
t.nameDest, t.step, t.amount,
fc.depth + 1
from fraud_chain as fc
join transactions t
on fc.next_acc = t.nameOrig and fc.step < t.step
where t.isfraud = 1 and t.type = 'TRANSFER' and fc.depth < 5),

rolling_fraud as (select nameOrig, step,
SUM(isfraud) OVER (partition by nameOrig order by step rows between 4 preceding and current row) as fraud_rolling
from fraud_chain)

select * from rolling_fraud 
where fraud_rolling >0;


select * from fraud_chain ;

# after running this query it gets that the server connection is lost, means that the query is too heavy so connection is forecefull lost 
# due to recursion and large no. of rows  
# 	query is missing TWO BIG THINGS THAT IS DEPTH LIMIT AND CYCLE PROTECTION 

-- 2. Analysing fraudalent activity over time 
-- use a cte to calculate the rolling sum of fraudalent transaction fro each account over the last 5 steps 
with rolling_fraud as (select nameOrig, step,
SUM(isfraud) OVER (partition by nameOrig order by step rows between 4 preceding and current row) as fraud_rolling
from fraud_chain)

select * from rolling_fraud 
where fraud_rolling >0;

-- 3. Complex fraud detection using multiple cte 
-- using multiple cte to identify accounts with sus activities inclusing large transfers , consecutive transactions witout balance change and flagged transactions 
with large_transfer as(
select nameOrig, step, amount from transactions where type = 'TRANSFER' and amount >5000000),
no_balance_change as(
select nameOrig, step, oldbalanceOrg, newbalanceOrig from transactions where oldbalanceOrg = newbalanceOrig),
flagged_transacs as (
select nameOrig, step, isFlaggedFraud from transactions where isFlaggedFraud = 1)

select lt.nameOrig
from large_transfer as lt 
join no_balance_change as nbc on lt.nameOrig = nbc.nameOrig and lt.step = nbc.step
join 
flagged_transacs ft on lt.nameOrig = ft.nameOrig and lt.step = ft.step;

# this query obv have to run through entire 6.3 m rows , so what we will do is that since we have to write queries with multiple cte the taking the most row shredding one at the top and from 
#that cte do the second cte from statement and similarly for the third one
WITH flagged_transacs AS (
    -- Step 1: smallest dataset first
    SELECT nameOrig, step, type, amount, oldbalanceOrg, newbalanceOrig
    FROM transactions
    WHERE isFlaggedFraud = 1
),

large_transfer AS (
    -- Step 2: large transfers only from flagged transactions
    SELECT nameOrig, step, amount, oldbalanceOrg, newbalanceOrig
    FROM flagged_transacs
    WHERE type = 'TRANSFER'
      AND amount > 5000000
),

no_balance_change AS (
    -- Step 3: suspicious balance behaviour
    SELECT nameOrig, step, amount
    FROM large_transfer
    WHERE oldbalanceOrg = newbalanceOrig
)

SELECT *
FROM no_balance_change;


#rather than going with multiple cte we can do it directly as well
with new_optimised_query as (
select nameOrig,
step,
amount,
oldbalanceOrg,
newbalanceOrig,
isFlaggedFraud
from transactions
where type = 'TRANSFER'
and amount >5000000
AND oldbalanceOrg = newbalanceOrig
and isFlaggedFraud = 1
)
select nameOrig, step
from  new_optimised_query;


-- 4. write me a query that checks if the computed new_updated _balance is same as the actual newbalanceDest in the table.
-- if they arw equal it return the rows
# old balance + amount = new balance 
with updated_balance as (
select nameOrig, amount , oldbalanceDest , newbalanceDest, (amount + oldbalanceDest) as new_updated_balance
from transactions
)
select * from updated_balance where new_updated_balance = newbalanceDest;

-- 5 .detect transaction with zero balance before and after 
select nameOrig, amount , oldbalanceDest , newbalanceDest
from transactions where  oldbalanceDest = newbalanceDest;
