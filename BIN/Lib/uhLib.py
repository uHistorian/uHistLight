#################################################################################
#
#  	UHistorian General Library
#
#  	Title:  	UHLib.py
#  	By:     	M.Daigle
#  	Date:   	October 11, 2016
#
#  	Modified by     Date		Comments
#
##################################################################################
import os,sys
import time
import datetime
import shutil

def FormatVal(varValue,intDigit):
    if intDigit == 0:
        strVal = format(varValue,'.0f')
    elif intDigit == 1:
        strVal = format(varValue,'.1f')
    elif intDigit == 2:
        strVal = format(varValue,'.2f')
    elif intDigit == 3:
        strVal = format(varValue,'.3f')
    elif intDigit == 4:
        strVal = format(varValue,'.4f')
    elif intDigit == 5:
        strVal = format(varValue,'.5f')
    else:
        strVal = varValue
    return strVal